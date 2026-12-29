extends Node3D
## The player and the world are the only persistent owners. One resident room at most.
const Layout = preload("res://native/interior_world/layout.gd")
const Fixture = preload("res://native/interior_world/fixture.gd")
const Sound = preload("res://native/interior_world/sound.gd")
const Mail = preload("res://native/interior_world/mail.gd")
var player
var demo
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
		active.free()
		active = null
	zone = next
	if zone.is_empty(): return
	active = Mail.new() if zone in ["morozov/stairs","morozov/entrance"] else (preload("upper.gd").new() if data.has("upper") else Fixture.new())
	add_child(active)
	var p: Vector3 = data.pose.origin
	active.build(data,player.world,p.distance_to(last_eye)>10.)
	audio = Sound.new()
	active.add_child(audio)
	audio.setup(active)

func _shelter(covered: bool):
	if covered==snow_hidden: return
	var snow = demo.get_node_or_null("Snowfall")
	if not snow or not snow.particles: return
	if covered and not snow.particles.visible: return
	snow.particles.visible = not covered
	snow_hidden = covered

func _physics_process(dt: float):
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
