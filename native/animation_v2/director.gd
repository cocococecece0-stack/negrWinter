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
var flight:=preload("flight.gd").new()
var guardian:=preload("guardian.gd").new()
var last_capture:={}

static func mount(scene:Node3D,expedition:bool):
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
		flight.bind(game.hero)
		motion.feet.edges.bind_city(game.city)

func _history(action:StringName,_record:Dictionary):
	if action in [&"object",&"sector",&"restore"]: interrupt()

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
	flight.reset()
	in_jump=false
	hands.stop()
	safety.reset()
	if north and game.player.is_physics_processing() and game.player.camera.is_inside_tree() and game.player.shoulder.view.current:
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
		in_jump=false
	else:
		var car=game.car
		frame.merge({"position":game.hero.global_position,"velocity":game.vel,"yaw":game.hero.global_rotation.y,
			"grounded":game.grounded,"flying":game.flying,"climbing":game.wallwalk.active,"pitch":game.pitch,
			"dash":game.surge>0.,"riding":car.occupied or car.swinging!=0,
			"transfer":("enter" if car.occupied else "exit") if car.swinging else "steer"})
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
		var next_zone:=str(d.district)
		if next_zone!=zone:
			interrupt()
			zone=next_zone
	var s:=capture()
	if motion.previous.is_finite() and motion.previous.distance_squared_to(s.position)>16.: interrupt()
	last_capture=s
	var space:=get_world_3d().direct_space_state
	var wing:String=motion.wing
	var out:=motion.advance(s,dt,bank,space)
	if north:
		var p=game.player
		safety.expedition(p,space,dt)
		var first:bool=not p.shoulder.enabled or not p.shoulder.visible
		body.dress(p,first,out)
		var result:=hands.update(p,dt,first,p.camera.global_basis.z*safety.pull)
		if result: action_impact.emit(result.id,result.point,.58,event_id())
	else:
		driver.apply(game.car,out,sway,dt)
		if game.hero.visible and not game.wallwalk.active:
			Body.suit(game.hero,out)
			flight.apply(game.hero,motion,s,dt,game.cam.global_position.distance_to(s.position))
		if guardian.update(game,self,dt):
			action_impact.emit(&"guardian",game.boss.global_position,.9,event_id())
		if wing!=motion.wing:
			wing_motion.emit(motion.wing,clampf(.25+s.velocity.length()/72.,.25,1.),event_id())
		safety.pacific(game,space,dt,driver.offset*sway)
	_contact(s)
	usec=Time.get_ticks_usec()-tick
