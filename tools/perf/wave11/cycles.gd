extends "res://tools/perf/wave9_slot6_route.gd"
## Real title buttons, Atlas touch dispatcher, Field F8. This is not a fast
## travel test. No seeded permits, forced save data or avatar positioning.
var rate:=30

func ticks(count:int):
	for i in count:await physics_frame

func drive(game):
	var pad=game.ui.touch
	pad.update_state()
	pad.press(KEY_E)
	await ticks(3*rate)
	check(game.car.occupied and not game.car.swinging and pad.driving,"driver")
	if not errors.is_empty():return
	pad.press(KEY_C)
	check(game.car.cockpit,"cockpit")
	var parked:Vector3=game.car.position
	for b in pad.buttons:
		if b[1]==pad.GAS:pad.simulate(1,b[0].get_center(),true)
	await ticks(rate)
	pad.simulate(1,Vector2.ZERO,false)
	var distance:=parked.distance_to(game.car.position)
	print("CABIN ",parked," -> ",game.car.position," moved=",distance)
	check(distance>.1,"gas pedal")
	# Brake to rest and exercise a real exit before the next departure.
	for b in pad.buttons:
		if b[1]==KEY_SPACE:pad.simulate(2,b[0].get_center(),true)
	await ticks(rate)
	pad.simulate(2,Vector2.ZERO,false)
	await ticks(rate)
	pad.press(KEY_E)
	await ticks(3*rate)
	check(not game.car.occupied and not game.car.swinging and pad.hands.is_empty(),"driver exit")

func cycles():
	if change_scene_to_file(SHELL)!=OK:return false
	if not await wait_for(func():return settled(SHELL) and is_instance_valid(current_scene.front)):return false
	await press("new")
	await press("confirm")
	if not await wait_for(func():return settled(ATLAS) and current_scene.ready_to_play):return false
	await ticks(10)
	check(current_scene.ui.menu=="" and not paused,"new game")
	for i in 10:
		var atlas=current_scene
		var weak_atlas:WeakRef=weakref(atlas)
		frames.clear()
		atlas.ui.touch.press(KEY_M)
		check(atlas.ui.menu=="map","open map")
		atlas.ui.touch.press(KEY_8)
		if not await wait_for(func():return settled(FIELD) and current_scene.has_node("Transit")):return false
		await ticks(45)
		var g=current_scene
		check(not weak_atlas.get_ref(),"atlas freed")
		check(g.districts.tiles.size()==25 and g.player.is_on_floor(),"collisions")
		check(not paused and root.get_camera_3d()==g.player.camera and g.player.is_physics_processing(),"field controls")
		var light:="morozov/north/demo/flat01/light"
		check(g.interiors.interact(light) and g.world.rewind_object(light),"light / local rewind")
		check(g.world.save_world(),"save")
		stats("field"+str(i))
		stage("field"+str(i))
		var old:WeakRef=weakref(g)
		for down in [true,false]:
			var ev:=InputEventKey.new()
			ev.keycode=KEY_F8
			ev.pressed=down
			root.push_input(ev,true)
		if not await wait_for(func():return settled(ATLAS) and current_scene.ready_to_play):return false
		await ticks(12)
		check(not old.get_ref(),"field freed")
		print("LAND name=",root.get_camera_3d().get_path() if root.get_camera_3d() else "null"," owned=",root.get_camera_3d()==current_scene.get_node("MotionV2").safety.proxy," paused=",paused," menu=",current_scene.ui.menu," controls=",current_scene.ui.touch.hands.size()," entry=",current_scene.has_meta("boot_stamp"))
		var motion=current_scene.get_node("MotionV2")
		var lens:=root.get_camera_3d()
		check(motion.game==current_scene and motion.safety.original==current_scene.cam
			and lens==motion.safety.proxy and lens.current and lens.global_transform.is_finite()
			and is_equal_approx(lens.fov,current_scene.cam.fov),"returned MotionV2 lens")
		check(not paused and current_scene.ui.menu=="" and current_scene.ui.touch.hands.is_empty(),"released controls")
		stats("back"+str(i))
		stage("back"+str(i))
		if not errors.is_empty():return false
		if i==0:
			await drive(current_scene)
			if not errors.is_empty():return false
	return true

func run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	rate=30 if "--30hz" in args else 60
	Engine.physics_ticks_per_second=rate
	seed(14019)
	process_frame.connect(tick)
	check(await cycles(),"ten round trips")
	if current_scene:unload_current_scene()
	await ticks(20)
	stage("unloaded")
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0,"orphan nodes")
	print("W11_CYCLES_PASS" if errors.is_empty() else str(errors))
	quit(int(not errors.is_empty()))
