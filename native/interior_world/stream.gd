extends Node3D
## The player and the world are the only persistent owners. One resident room at most.
const Layout = preload("res://native/interior_world/layout.gd")
const Fixture = preload("res://native/interior_world/fixture.gd")
const Sound = preload("res://native/interior_world/sound.gd")
const Mail = preload("res://native/interior_world/mail.gd")
const Suite=preload("homes/suite.gd")
const Address=preload("homes/addresses.gd")
const Trim=preload("homes/millwork.gd")
var lease:=""
var landing:=Transform3D.IDENTITY
var resume_pending:=true
var player
var demo
const Morning=preload("homes/espresso.gd")
var espresso:Morning
var active: Node3D
var audio: Sound
var zone := ""
var inside := false
var hint: Label
var snow_hidden := false
var last_eye := Vector3.INF
var rescan := 0.

func setup(actor):
	name = "InteriorWorld"
	player = actor
	demo = actor.get_parent()
	actor.world.state_changed.connect(_door_sound)
	actor.world.slot_loaded.connect(_loaded)

func _door_sound(id: String, _state: Dictionary):
	if not id.ends_with("/door") or not demo.interiors.door_colliders.has(id): return
	if DisplayServer.get_name()=="headless": return
	var door = demo.interiors.door_colliders[id]
	if player.global_position.distance_squared_to(door.global_position)>24.: return
	var latch := AudioStreamPlayer3D.new()
	latch.stream = Sound.voice(112.,.24,.93)
	latch.max_distance = 6.
	latch.volume_db = -8.
	add_child(latch)
	latch.global_position = door.global_position
	latch.finished.connect(latch.queue_free,CONNECT_ONE_SHOT)
	latch.play()

func _transition(data: Dictionary):
	var next: String = data.get("key","")
	inside = data.get("inside",false)
	_shelter(inside and data.get("city",-1)==0)
	if next==zone: return
	if player.life: player.life.grip.clear()
	if active:
		if hint: hint.hide()
		espresso=null
		active.free()
		active = null
	zone = next
	if zone.is_empty(): return
	if data.has("home"):
		active=Suite.new()
	else:
		active = Mail.new() if zone in ["morozov/stairs","morozov/entrance"] else (preload("upper.gd").new() if data.has("upper") else Fixture.new())
	add_child(active)
	var p: Vector3 = data.pose.origin
	active.build(data,player.world,p.distance_to(last_eye)>10.)
	if zone=="morozov/shop":
		espresso=Morning.new()
		espresso.install(active)
	audio = Sound.new()
	active.add_child(audio)
	audio.setup(active)
	if zone in Address.DOORS:
		var id:String=Address.DOORS[zone]
		var threshold:=Address.entrance(id)
		var panels:=Trim.new()
		panels.threshold(threshold,0.,Suite.Rooms.DYES[Address.BOOK.ROOMS.find(id)])
		Trim.place(active,panels.bake(),"StairDoor",16.)
		Trim.sign_at(active,threshold+Vector3(0,1.61,.094),0.,Address.title(id))

func _shelter(covered: bool):
	if covered==snow_hidden: return
	var snow = demo.get_node_or_null("Snowfall")
	if not snow or not snow.particles: return
	if covered and not snow.particles.visible: return
	snow.particles.visible = not covered
	snow_hidden = covered

# Presentation only: interior streaming, sound, state and interactions still
# run normally. Hide an old notification as soon as transport takes control.
func prompts_suppressed() -> bool:
	if player.flight.enabled or player.driver or player.passenger: return true
	var city=demo.districts
	if city==null: return false
	if city.country.driving() or city.bus.riding or city.country.rail.riding: return true
	if city.xinhai and city.canal.riding: return true
	if city.night_city and city.night_city.tower and city.night_city.tower.riding: return true
	return city.aurelia and city.chapter.direction!=0

func _physics_process(dt: float):
	if hint and prompts_suppressed(): hint.hide()
	if resume_pending:
		resume_pending=false
		_resume_visit()
	if active is Suite:
		if active.contains(player.global_position):
			active.tick(player,dt,active.area!=0 or demo.interiors.powered)
			audio.move(player,true)
			var index:int=active.aim(player) if player.is_physics_processing() else -1
			if index>=0: _display(_key()+active.prompt(index))
			else: _feedback()
			return
		# Fast travel and world resets beat a pending residence visit.
		_forget()
		_transition({})
		last_eye=Vector3.INF
	var eye: Vector3 = player.global_position
	rescan -= dt
	if eye.distance_squared_to(last_eye)>.0225 or rescan<=0.:
		last_eye = eye
		rescan = .1 if active or absf(eye.x)<20. else .25
		_transition(Layout.locate(demo,eye))
	if not active:
		_feedback()
		return
	var d := active.global_position.distance_squared_to(eye)
	if zone=="morozov/stairs": d = Vector2(eye.x+2.28,eye.z-2.5).length_squared()
	# In a deep room the entrance display can be much closer than the desk.
	# This LOD distance must never extend the actual interaction range.
	var lod_distance:=d
	if not active is Mail and active.stock.lamp:
		lod_distance=minf(d,active.stock.lamp.global_position.distance_squared_to(eye))
	if active.far and lod_distance<81.: active.set_distance(false)
	elif not active.far and lod_distance>121. and zone!="morozov/stairs": active.set_distance(true)
	var supply: bool = active.area!=0 or demo.interiors.powered
	if active is Fixture: active.stock.tick(player,dt,supply)
	active.animate(dt,supply,d<7.84)
	if espresso: espresso.tick(dt)
	audio.move(player,inside and not active.counter)
	var i := -1
	var close := d<14.
	if active is Fixture and not close:
		var stock=active.stock
		close=(stock.front and stock.front.global_position.distance_squared_to(eye)<10.) or (stock.extra and stock.extra.global_position.distance_squared_to(eye)<6.)
	if inside and close and player.is_physics_processing():
		i = active.aim(player)
	if player.life and player.life.grip.held:
		_display("Действие · Вернуть на место")
		return
	if _at_stairs():
		_display(_key()+"Подняться · "+Address.title(Address.DOORS[zone]))
		return
	if _at_machine():
		_display(_key()+espresso.request().label)
		return
	if i<0:
		_feedback()
		return
	var controls := "Действие" if Fixture.Visual.mobile() else "E"
	var text: String = controls+"  ·  "+active.prompt(i)
	if player.life and active is Fixture:
		var clue: String = player.life.echoes.clue(zone,active,i)
		if i==2 and not active.target[2] and clue.is_empty(): clue = "Удерживайте, чтобы взять"
		if not player.life.message.is_empty(): clue = player.life.message
		if not clue.is_empty(): text += "\n"+clue
	_display(text)

func _feedback():
	var life = player.life
	if life and not life.message.is_empty(): _display(life.message)
	elif life and not life.prompt.is_empty() and not Fixture.Visual.mobile(): _display("E  ·  "+life.prompt)
	elif hint: hint.hide()

func _display(text: String):
	if prompts_suppressed():
		if hint: hint.hide()
		return
	if not hint:
		var hud = demo.get_node_or_null("MissionHUD")
		if not hud: return
		hint = Label.new()
		hint.name = "InteriorHint"
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_constant_override("outline_size",6)
		hint.add_theme_color_override("font_outline_color",Color("13141c"))
		hud.add_child(hint)
		hint.set_anchors_preset(Control.PRESET_CENTER)
		hint.offset_left = -205.
		hint.offset_right = 205.
		hint.offset_top = 52.
		hint.offset_bottom = 112.
	hint.text = text
	hint.show()

func try_use(rewind: bool) -> bool:
	if player.life and (player.life.grip.returning>0. or player.life.grip.put(rewind)): return true
	if not active or not inside: return false
	if active is Suite:
		return _use_home(rewind)
	if _at_stairs():
		if not rewind: _enter(Address.DOORS[zone],active.global_transform)
		return true
	if _at_machine():
		if espresso.use(rewind): player.viewmodel.play_action("rewind" if rewind else "interact")
		return true
	var i: int = active.aim(player)
	if i<0: return false
	if i==4 or i==6:
		var place=active.seat if i==4 else active.stock.extra
		if not rewind or place.sitting: place.toggle(player)
		return true
	var ok: bool
	if player.life and active is Fixture:
		ok = player.life.echoes.use(zone,active,i,rewind)
		if ok and not rewind and i==2: player.life.grip.arm(active)
	else:
		ok = active.activate(i,rewind)
	if ok:
		player.viewmodel.play_action("rewind" if rewind else "interact")
	# Never pass a targeted rewind without history on to a different quest/object.
	return true

func _key()->String:
	return ("Действие" if Fixture.Visual.mobile() else "E")+" · "

func _at_machine()->bool:
	return espresso and inside and player.is_physics_processing() and espresso.aimed(player)

func _at_stairs()->bool:
	if not inside or zone not in Address.DOORS or not player.is_physics_processing(): return false
	if player.driver or player.passenger or player.flight.enabled or is_instance_valid(player.seat_owner): return false
	return Address.aimed(player,active.to_global(Address.entrance(Address.DOORS[zone])+Vector3(0,1.385,.11)),.43,2.84)

func _move_to(position_3d:Vector3,yaw:float):
	player.global_position=position_3d
	player.rotation=Vector3(0,yaw,0)
	player.camera.rotation=Vector3.ZERO
	player.velocity=Vector3.ZERO
	player.touch_jump=false
	player.reset_physics_interpolation()
	last_eye=Vector3.INF
	rescan=0.

func _enter(id:String,lobby:Transform3D):
	var pose:=Address.floor_pose(id)
	var spawn:=pose*Vector3(2.58,.98,6.04)
	if not Address.clear_at(player,spawn):
		player.life.notify("Площадка занята")
		return
	landing=lobby
	lease=id
	_transition({"key":"home/"+id,"city":Address.city(id),"variant":0,"home":id,"pose":pose,"inside":true})
	_move_to(spawn,pose.basis.get_euler().y)
	player.world.progress[Address.SLOT]=lease
	player.viewmodel.play_action("interact")

func _forget():
	if player.world.progress.get(Address.SLOT)==lease:
		player.world.progress.erase(Address.SLOT)
	lease=""

func _leave():
	var pos:=Address.entrance(lease)
	var space:=get_world_3d().direct_space_state
	for step in [1.64,2.04,1.20,2.46]:
		for side in [0.,-.57,.57]:
			var at:Vector3=landing*(pos+Vector3(side,.99,step))
			if not Address.clear_at(player,at): continue
			var support:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3.DOWN*1.17))
			if not support or support.normal.y<.88 or at.y-support.position.y<.905: continue
			var lobby:=Layout.locate(demo,at)
			if not lobby.get("inside",false) or Address.DOORS.get(lobby.key)!=lease: continue
			_forget()
			_move_to(at,landing.basis.get_euler().y+PI)
			_transition(lobby)
			player.viewmodel.play_action("interact")
			return
	player.life.notify("На площадке кто-то стоит")

func _use_home(rewind:bool)->bool:
	var index:int=active.aim(player)
	if index<0: return false
	if index==0:
		if not rewind: _leave()
	elif index==5 or index==10:
		var place=active.stock.extra if index==5 else active.sofa
		if not rewind or place.sitting: place.toggle(player)
	elif active.activate(index,rewind):
		player.viewmodel.play_action("rewind" if rewind else "interact")
		if active.contact.is_valid(): active.contact.call(index%4)
	return true

func _loaded():
	resume_pending=true

func _resume_visit():
	var book:Dictionary=player.world.progress
	var key=book.get(Address.SLOT)
	if not key is String or key not in Address.FLATS or demo.replay: return
	if book.has("passenger_v4") or player.driver or player.passenger: return
	var city=demo.districts
	var district:int=[0,8,9,10][Address.city(key)]
	if district>0 and not demo.mission.completed: return
	if key=="attic":
		# JSON returns 4.0, which fails membership of an integer Array.
		var seals=book.get("noctis_seals",0)
		if not (seals is int or seals is float) or not (seals==2 or seals==3 or seals==4): return
	if demo.mission.completed and (not city.active or city.district!=district):
		if not city.travel(district): return
		demo.get_node("MissionHUD").explore()
		if not demo.transit.opened: demo.transit.toggle()
		if demo.transit.opened: demo.transit.toggle()
	if district==10 and city.night_city:
		var court:=2 if key=="attic" else 0
		if city.night_city.court!=court: city.night_city.visit(court)
		if city.night_city.court!=court: return
	var at:Vector3=Address.LANDINGS[key]
	if city.active: city.stream(at)
	var lobby:=Layout.locate(demo,at)
	if not lobby.get("inside",false) or Address.DOORS.get(lobby.key)!=key: return
	_enter(key,lobby.pose)

# The field map uses this before its generic fixture branch, so touch and E/R
# share the exact same ray and the same history. No panel or button is added.
func residence_action()->Dictionary:
	if not inside or not active: return {}
	if _at_machine(): return espresso.request()
	if _at_stairs(): return {"label":"Подняться · "+Address.title(Address.DOORS[zone]),"history":""}
	if active is Suite:
		var i:int=active.aim(player)
		if i>=0:
			return {"label":active.prompt(i),"history":active.history(i)}
	return {}
