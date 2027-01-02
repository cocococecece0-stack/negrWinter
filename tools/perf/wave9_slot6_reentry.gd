extends "res://tools/perf/wave9_slot6_route.gd"
## Cross-chart/rewind coverage. Only the mission and travel permits are seeded.
## This is separate from the unseeded player-input journey.
func visit():
	var game=current_scene
	var city=game.districts
	var light:="morozov/north/demo/flat01/light"
	check(game.interiors.interact(light) and game.world.rewind_object(light),"local rewind")
	game.mission._set_stage(3)
	game.mission._process(.016)
	if not game.transit.opened:game.transit.toggle()
	game.transit.choose(0)
	city.signals=255
	game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	for id in [8,0,9,0,10,0,8]:
		var old:WeakRef=weakref(city.tiles.values()[0])
		var chart:WeakRef=weakref(city.chapter) if city.chapter else null
		check(city.travel(id),"travel "+str(id))
		for i in 30:await physics_frame
		check(city.district==id and city.tiles.size()==25,"stream destination "+str(id))
		check(not old.get_ref() and (not chart or not chart.get_ref()),"release "+str(id))
		stage("region"+str(id))
		stats("region"+str(id))
		inventory(str(id))
	var session=load("res://native/interface/session.gd")
	session.remember(game,8)
	check(game.world.save_world() and session.inspect(0).region==8,"save Aurelia")
	var old:WeakRef=weakref(game)
	if change_scene_to_file(SHELL)!=OK:return false
	if not await wait_for(func():return settled(SHELL) and is_instance_valid(current_scene.front)):return false
	check(not old.get_ref(),"old Field released")
	await press("continue")
	if not await wait_for(func():return settled(FIELD) and current_scene.has_node("Transit")):return false
	for i in 40:await physics_frame
	check(current_scene.districts.district==8 and current_scene.districts.chapter!=null,"restore Aurelia")
	check(current_scene.districts.travel(0),"return Morozov")
	for i in 36:await physics_frame
	check(current_scene.player.is_on_floor(),"ground")
	current_scene.return_to_city()
	if not await wait_for(func():return settled(ATLAS) and current_scene.ready_to_play):return false
	for i in 12:await physics_frame
	# MotionV2 renders through the collision-safe proxy. Verify this scene's
	# live owner and its original camera, including the post-return lens.
	var motion=current_scene.get_node("MotionV2")
	var lens:Camera3D=root.get_camera_3d()
	check(motion.game==current_scene and motion.safety.original==current_scene.cam
		and lens==motion.safety.proxy and lens.current and lens.global_transform.is_finite()
		and is_equal_approx(lens.fov,current_scene.cam.fov),"Atlas camera")
	stage("return_atlas")
	return true

func run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--30hz" in args else 60
	process_frame.connect(tick)
	check(await journey(true),"new")
	if errors.is_empty():check(await visit(),"reentry")
	if current_scene:unload_current_scene()
	for i in 15:await process_frame
	stage("drained")
	print("W9_REGIONS ",errors)
	quit(int(not errors.is_empty()))
