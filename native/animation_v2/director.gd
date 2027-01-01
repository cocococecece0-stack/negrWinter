extends Node3D
## Read the complete physics tick. Only presentation nodes are written.
const Rig=preload("contract.gd")
const Bank=preload("bank.gd")
const Body=preload("body.gd")
signal footstep(surface:StringName,foot:StringName,world_position:Vector3,intensity:float,event_id:String)
signal action_impact(kind:StringName,world_position:Vector3,intensity:float,event_id:String)
signal wing_motion(phase:StringName,intensity:float,event_id:String)
var game
var north:=false
var bank:=Bank.new()
var motion:=preload("movement.gd").new()
var safety:=preload("clearance.gd").new()
var hands:=preload("reach.gd").new()
var body:=Body.new()
var sensitivity:=1.
var invert_y:=false
var sway:=1.
var usec:=0
var serial:=0
var zone:=""
var paused_actor:=false
var in_jump:=false
var driver:=preload("driver.gd").new()
var guardian:=preload("guardian.gd").new()
var last_capture:={}

static func mount(scene:Node3D,expedition:bool):
	if scene.has_node("MotionV2"):return scene.get_node("MotionV2")
	var instance=load("res://native/animation_v2/director.gd").new()
	instance.name="MotionV2"
	instance.north=expedition
	scene.add_child(instance)
	return instance

func _ready():
	game=get_parent()
	process_physics_priority=90
	add_child(bank)
	add_child(safety.proxy)
	if north:
		body.bind(self,game.player)
		motion.feet.edges.bind(game.get_node_or_null("StreetDressing"))
		safety.edges=motion.feet.edges
		game.world.history_step.connect(_history)
	else:
		body.bind(self,null)
		guardian.bind(game,body.tier)
		motion.feet.edges.bind_city(game.city)

	preload("res://native/interface/equipment/appearance.gd").attach(self)

func _history(action:StringName,_record:Dictionary):
	if action in [&"object",&"sector",&"restore"]: _release_view()

func _release_view():
	# End a visual loan without replaying the launch animation/sound on a
	# courier still in flight. The world owner resolves actual transforms.
	if not (game.player.flight.enabled if north else game.flying):
		interrupt()
		return
	cancel_touch()
	motion.overlays.clear()
	motion.feet.reset()
	driver.reset()
	# Keep the swept proxy current until the resumed frame has a safe arm.
	safety.arm=INF
	safety.blend=0.
	safety.last_output=Vector3.INF

func configure(options:Dictionary):
	sensitivity=clampf(options.get("sensitivity",sensitivity),.2,3.)
	invert_y=options.get("invert_y",invert_y)
	sway=clampf(options.get("sway",sway),0.,1.)

func look(v:Vector2) -> Vector2:
	return v*Vector2(sensitivity,-sensitivity if invert_y else sensitivity)

func pose(token:int,label:StringName,seconds:float) -> bool:
	return motion.command("pose",token,label,seconds)

func gesture(token:int,label:StringName,seconds:float) -> bool:
	return motion.command("gesture",token,label,seconds)

func aim(token:int,target:Vector3,seconds:float) -> bool:
	return motion.command("aim",token,target,seconds)

func cancel(token:int):
	motion.cancel(token)

func interrupt():
	motion.reset()
	driver.reset()
	body.reset()
	in_jump=false
	hands.stop()
	safety.reset()
	if not borrowed and north and game.player.is_physics_processing() and game.player.camera.is_inside_tree() and game.player.shoulder.view.current:
		game.player.camera.make_current()

func cancel_touch():
	hands.stop()
	cancel(-1)
	in_jump=false

func attempt():
	if north and hands.start(game.player):
		gesture(-1,&"reach",.67)
		aim(-1,hands.active.point,.67)

func event_id() -> String:
	serial+=1
	return "%s/%s/%s"%[get_instance_id(),Engine.get_physics_frames(),serial]

func _contact(s:Dictionary):
	var climate=game.get_node_or_null("Climate")
	for i in 2:
		if not (motion.steps & (1<<i)): continue
		var hit:Dictionary=motion.feet.contacts[i]
		if not hit: continue
		var surface:StringName=hit.get("surface",hit.collider.get_meta(&"surface",&"unknown"))
		if surface==&"unknown" and climate: surface=climate.contact.surface(hit.position,climate)
		footstep.emit(surface,&"right" if i else &"left",hit.position,clampf(s.velocity.length()*.14,.14,1.),event_id())

func capture() -> Dictionary:
	var frame:={"version":Rig.VERSION,"crouch":Input.is_key_pressed(KEY_CTRL),"roll":Input.is_key_pressed(KEY_ALT)}
	if north:
		var p=game.player
		frame.merge({"position":p.global_position-Vector3.UP*.9,"velocity":p.get_real_velocity(),
			"grounded":p.is_on_floor(),"yaw":p.global_rotation.y,"pitch":p.camera.rotation.x,"jump":in_jump})
		if p.flight.enabled: p.flight.capture(frame)
		in_jump=false
	else:
		var car=game.car
		frame.merge({"position":game.hero.global_position,"velocity":game.vel,"yaw":game.hero.global_rotation.y,
			"grounded":game.grounded,"flying":game.flying,"climbing":game.wallwalk.active,"pitch":game.pitch,
			"dash":game.surge>0.,"riding":car.occupied or car.swinging!=0,
			"transfer":("enter" if car.occupied else "exit") if car.swinging else "steer"})
		if game.flying and game.flight.enabled: game.flight.capture(frame)
	return frame

func _physics_process(dt:float):
	if get_tree().paused: return
	if not north and (not game.ready_to_play or game.ui.menu!="" or game.smoke): return
	var tick:=Time.get_ticks_usec()
	if north:
		if not game.player.is_physics_processing():
			if not paused_actor:
				interrupt()
				body.actor.hide()
				paused_actor=true
			return
		paused_actor=false
		var d=game.districts

		var next_zone:=str(d.district)+"."+str(d.country.outside)
		if next_zone!=zone:
			if not game.player.flight.enabled: interrupt()
			zone=next_zone
	var s:=capture()
	if motion.previous.is_finite() and motion.previous.distance_squared_to(s.position)>16.:
		if north and s.get("flying",false): motion.previous=s.position-s.velocity*dt
		else: interrupt()
	s["tick"]=Engine.get_physics_frames()
	s["camera_owner"]=borrowed
	last_capture=s
	var space:=get_world_3d().direct_space_state
	var wing:String=motion.wing
	var region:=region_id()
	s["region_id"]=region
	if north:s.crouch=game.player.crouched
	var car=game.player.driver.car if north and game.player.driver else (null if north else game.car)
	if north:s["riding"]=car!=null or game.player.passenger!=null
	if wind_source.is_valid():
		var wind=wind_source.call(s.position,region)
		if wind is Vector3 and wind.is_finite():s["wind"]=wind
	elif north and not s.get("flying",false):
		var climate=game.get_node_or_null("Climate")
		if climate:
			var air:Vector2=climate.wind_velocity
			s["wind"]=Vector3(air.x,0.,air.y)
	body.select(region,s.get("flying",false) or motion.opening>.04)
	var out:=motion.advance(s,dt,bank,space)
	var at:Transform3D
	var mode:=0
	if north:
		var p=game.player
		at=Transform3D(p.global_basis,s.position)
		if s.get("flying",false) and not s.riding:
			hands.stop()
			if not borrowed: mode=safety.airborne(p,space,dt)
		elif not s.riding:
			if not borrowed:safety.expedition(p,space,dt)
			var first:bool=not p.shoulder.enabled or not p.shoulder.visible
			mode=int(first)
			var result:=hands.update(p,dt,first,p.camera.global_basis.z*safety.pull)
			if result: action_impact.emit(result.id,result.point,.58,event_id())
		else:
			hands.stop()
			mode=1
	else:
		at=game.hero.global_transform
		guardian.update(game,dt)
	if wing!=motion.wing:
		wing_motion.emit(motion.wing,clampf(.25+s.velocity.length()/72.,.25,1.),event_id())
	if car:
		driver.apply(car,out,sway,dt)
		if north or not game.hero.visible:
			at=car.global_transform
			driver.seated(car,out)
			mode=2 if car.cockpit else 3
		if not north and not borrowed:safety.pacific(game,space,dt,driver.offset*sway)
	elif driver.model!="":driver.reset()
	s["view"]=mode
	s["outfit"]=body.outfit
	if not borrowed:
		s["camera_owner"]="vehicle" if car and car.occupied else "passenger" if s.riding else "flight" if s.get("flying",false) else "climb" if s.get("climbing",false) else "walk"
	body.dress(at,mode,out)
	body.secondary(s,motion,dt)
	if not s.riding:_contact(s)
	usec=Time.get_ticks_usec()-tick

var wind_source:Callable

func snapshot()->Dictionary:
	var copy=last_capture.duplicate(true)
	copy.make_read_only()
	return copy

var borrowed:=""
func region_id()->String:
	if not north:return "ATLAS"
	var d=game.districts
	if d.country and d.country.outside:return "CORRIDORS"
	if d.aurelia:return "AURELIA"
	if d.xinhai:return "XINHAI"
	if d.night_city:return "NOCTIS"
	return "CORRIDORS" if d.district<0 or d.district>10 else "MOROZOV"

func wardrobe(id:String,slots:Dictionary={})->bool:
	if id!="" and not Body.Looks.Catalog.outfits.has(id):return false
	if not body.change(id if id else Body.Looks.CUT[region_id()],slots):return false
	body.failed=false
	body.chosen=id
	return true

func borrow_camera(token:String)->bool:
	if token.is_empty() or (borrowed and borrowed!=token):return false
	if borrowed==token:return true
	borrowed=token
	_release_view()
	return true

func release_camera(token:String):
	if token!=borrowed or not token:return
	borrowed=""
	_release_view()

func _notification(what:int):
	if not is_node_ready(): return
	# An in-game sheet must freeze the current visual camera and pose, not
	# reset it to the eye while the third-person actor remains visible.
	if what==NOTIFICATION_PAUSED or (what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and get_tree().paused):
		cancel_touch()
		driver.reset()
	elif what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		interrupt()
