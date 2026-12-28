extends SceneTree
## Same scene, eyes, weather and four frames per city on both revisions.
## Does not read images from the viewport. Use an isolated data directory.

func _initialize():
	call_deferred("_run")

func _run():
	assert(DisplayServer.get_name() != "headless")
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	var cam = demo.player.camera
	for id in [0,9]:
		if id == 9:
			demo.transit.toggle()
			demo.transit.choose(9)
			assert(demo.districts.xinhai)
		demo.player.set_physics_process(false)
		demo.get_node("Weather").set_weather(0)
		var eye = Vector3(.7,1.67,15.) if id == 0 else Vector3(11958,1.65,-12)
		demo.player.rotation = Vector3.ZERO
		demo.player.position = eye-cam.position
		demo.districts.stream(demo.player.position)
		cam.fov = 55 if id == 0 else 72
		cam.look_at(Vector3(.1,2.4,-6) if id == 0 else Vector3(11978,.4,-18))
		print("START ",id)
		for i in 4:
			await RenderingServer.frame_post_draw
			print("C ",id," ",i," ",
				root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," ",
				root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," ",
				snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1))
	demo.transit.toggle()
	demo.transit.choose(0)
	assert(not demo.districts.xinhai)
	demo.free()
	print("PASS two cities")
	quit()
