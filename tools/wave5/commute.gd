extends "res://tools/interior_world/routes.gd"
## One unlocked-district fixture. All threshold, driving and modal transitions
## below this point use the real player and the production input handlers.
const Session=preload("res://native/interface/session.gd")
const Ticket=preload("res://native/campaign/slots.gd")
var overlay
var core
var hz:=60
var done:=0

func finger(id:int,point:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=point
	e.pressed=down
	assert(touch.handle_touch(e))

func key(code:int):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func idle(frames:int):
	for i in frames: await process_frame

func looking_through(source:Camera3D)->bool:
	var safety=demo.get_node("MotionV2").safety
	var active:=root.get_camera_3d()
	return active==source or (active==safety.proxy and safety.original==source)

func free_input():
	assert(not paused and not overlay.hub.visible and overlay.sheet=="" and not overlay.atlas)
	assert(touch.touches.is_empty() and touch.stick_index==-1 and touch.look_index==-1)
	assert(p.touch_move==Vector2.ZERO and not p.touch_sprint and not p.touch_jump)
	assert(overlay.phone_taps.is_empty())

func trip(i:int):
	var origin:Vector3=demo.interiors.suites["flat01"].get_parent_node_3d().global_position
	var door:="morozov/north/demo/flat01/door"
	var porch:=origin+Vector3(0,0,4.66)
	if i==0: await spawn(porch)
	else: await go(porch)
	assert(not stream.inside)
	aim_at(origin+Vector3(0,1.35,3.5))
	key(KEY_E)
	await ticks(hz/2)
	assert(demo.world.states[door].active)
	await go(origin+Vector3(0,0,1.1))
	await go(origin+Vector3(1.8,0,1.1))
	assert(stream.inside and stream.zone=="morozov/flat01" and core.get_node("Neighborhood").context().home)
	await go(origin+Vector3(0,0,1.1))
	await go(porch)
	assert(not stream.inside)
	# The leaf retracts behind the wall. Use the local rewind once clear of its path.
	assert(demo.world.rewind_object(door))
	await ticks(hz/2)
	assert(not demo.world.states[door].active)
	var lane:=Vector3(-19.2,0.,.65)
	await go(lane)
	assert(issues.is_empty())
	p.camera.rotation=Vector3.ZERO
	p.rotation=Vector3(0,PI,0)
	# A phone down before a camera change cannot complete afterwards.
	finger(9,overlay.phone_rect.get_center(),true)
	tap("VIEW")
	finger(9,overlay.phone_rect.get_center(),false)
	assert(not overlay.hub.visible and overlay.phone_taps.is_empty())
	await ticks(10)
	assert(p.shoulder.enabled and looking_through(p.shoulder.view),str([p.position,p.shoulder.reach,p.shoulder.enabled,root.get_camera_3d(),p.camera.rotation]))
	# Between the early shoulder pass and MotionV2, no optical hand-off
	# is allowed if the camera already belongs to that same shoulder.
	var current:=root.get_camera_3d()
	assert(current==p.shoulder.view)
	p.shoulder._physics_process(0.)
	assert(root.get_camera_3d()==current)
	if not city.country.near_car(): key(KEY_K)
	await ticks(3)
	assert(city.country.near_car(),str([p.position,city.country.tour]))
	overlay.sync()
	tap("USE")
	await ticks(3)
	var ride=city.country.tour
	assert(ride.riding and root.get_camera_3d()==ride.camera and p.driver==ride)
	var cabin:bool=ride.car.cockpit
	tap("VIEW")
	assert(ride.car.cockpit!=cabin)
	var screen:=root.get_visible_rect().size
	var boxes:Dictionary=overlay.drive_layout.boxes
	finger(1,boxes.GAS.get_center(),true)
	finger(2,screen*Vector2(.64,.44),true)
	finger(3,boxes.BRAKE.get_center(),true)
	finger(5,boxes.LEFT.get_center(),true)
	assert(touch.touches.get(1)=="DRIVE_GAS" and touch.look_index==2 and touch.touches.get(3)=="JUMP")
	assert(touch.touches.get(5)=="DRIVE_LEFT" and p.touch_move==Vector2(-1,-1))
	tap("ATLAS")
	await idle(2)
	assert(paused and overlay.atlas and overlay.sheet=="ATLAS" and touch.touches.is_empty())
	var stop:int=core.db.tick
	await idle(3)
	assert(core.db.tick==stop)
	key(KEY_ESCAPE)
	await idle(2)
	free_input()
	assert(root.get_camera_3d()==ride.camera)
	demo.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(paused and overlay.sheet=="PAUSE" and not demo.world.save_failed)
	demo.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	key(KEY_ESCAPE)
	await idle(2)
	free_input()
	overlay.sync()
	tap("USE")
	await ticks(10)
	assert(not ride.riding and p.driver==null and p.shoulder.enabled and looking_through(p.shoulder.view))
	tap("VIEW")
	await ticks(3)
	assert(looking_through(p.camera) and not p.shoulder.enabled)
	finger(7,overlay.phone_rect.get_center(),true)
	finger(7,overlay.phone_rect.get_center(),false)
	assert(overlay.hub.visible and overlay.hub.page=="phone" and paused!=overlay.hub.phone_live)
	key(KEY_ESCAPE)
	await idle(2)
	free_input()
	assert(get_nodes_in_group("causal_v4")==[core] and core.world==demo.world)
	assert(core.current_region()=="MOROZOV")
	done+=1
	print("COMMUTE ",hz," lap=",i+1," tick=",core.db.tick," save=",demo.world.save_generation," p=",p.position," nodes=",get_node_count())

func _run():
	var args:=OS.get_cmdline_user_args()
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or not "--disposable" in args:
		quit(2)
		return
	hz=30 if "--hz30" in args else 60
	Engine.physics_ticks_per_second=hz
	var ticket:=ConfigFile.new()
	ticket.set_value("campaign","slot","ticket_02")
	assert(ticket.save(Ticket.FILE)==OK)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	await idle(5)
	var game=current_scene
	assert(game.causal.world.save_slot=="slot_01" and Ticket.current()=="ticket_02")
	if "--interactive" in args:
		assert(paused and game.ui.hub.page=="title")
		for label in ["new","confirm"]:
			await idle(3)
			assert(game.ui.hub.buttons.has(label))
			var point:Vector2=game.ui.hub.buttons[label].get_global_rect().get_center()
			for down in [true,false]:
				var tap_event:=InputEventScreenTouch.new()
				tap_event.index=3
				tap_event.position=point
				tap_event.pressed=down
				root.push_input(tap_event,true)
		await idle(10)
		game=current_scene
	assert(not paused and Session.active==0 and game.ui.menu=="")
	await ticks(hz)
	var stamp:int=game.causal.db.tick
	assert(stamp>=60 and game.save_game() and not Session.inspect(0).world)
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	await scene_changed
	await idle(5)
	demo=current_scene
	core=demo.causal
	touch=demo.get_node("TouchControls")
	overlay=touch.overlay
	city=demo.districts
	p=demo.player
	stream=p.interior_world
	assert(demo.world.save_slot=="slot_01" and core.db.tick>=stamp and core.db.tick<stamp+20)
	demo.mission._set_stage(3)
	p.position=Vector3(0,1,19)
	demo.mission._process(.016)
	assert(demo.mission.completed)
	demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(10)
	var start:int=core.db.tick
	await ticks(hz)
	assert(core.db.tick==start+60)
	var climate=demo.get_node("Climate")
	var now:int=core.db.tick
	climate._process(.31)
	climate._process(.27)
	assert(core.db.tick==now and is_equal_approx(climate.clock.seconds,float(now)/60.))
	var laps:=20 if "--long" in args else 10
	for i in laps:
		await trip(i)
		assert(done==i+1)
	assert(issues.is_empty() and not demo.world.save_failed)
	assert(Session.inspect(0).world)
	unload_current_scene()
	await idle(10)
	assert(get_nodes_in_group("causal_v4").is_empty() and get_node_count()==1)
	print("W5_COMMUTE_PASS hz=",hz," cycles=",done)
	quit()
