extends SceneTree
## Same script on both worktrees. Read rendered counters, save no images.
func _initialize():call_deferred("run")
func run():
	assert("--disposable" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless")
	assert(not FileAccess.file_exists("user://tide.cfg"))
	seed(103)
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var car=game.car
	for key in ["pacific","saloon"]:
		if "--single" in OS.get_cmdline_user_args() and key!="pacific":break
		car.Catalog.mount(car,car.Catalog.lookup(key))
		game.hero.position=car.to_global(Vector3(-2.35,0,car.spec.seat.z-.064))
		game.command(KEY_E)
		for i in 72:game.move(1./60.)
		assert(car.occupied and not car.swinging)
		if not car.cockpit:game.command(KEY_C)
		game.day=key=="saloon"
		game.weather=2 if game.day else 0
		car.surface=2 if game.day else 0
		game.atmosphere()
		for i in 74:game.drive(1./30.,Vector3.ZERO,true,false)
		root.disable_3d=false
		for i in 2:
			game.drive(1./30.,Vector3.ZERO,true,false)
			await RenderingServer.frame_post_draw
			RenderingServer.force_sync()
		RenderingServer.force_sync()
		var camera:=root.get_camera_3d()
		assert(camera.global_position.distance_to(car.to_global(car.spec.eye))<.003 and camera.is_current())
		var visible:=Viewport.RENDER_INFO_TYPE_VISIBLE
		var counts:=root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		assert(counts>0)
		print("CABIN_RENDER ",key," eye=",camera.global_position," fov=",camera.fov,
			" size=",root.size," scale=",root.scaling_3d_scale," calls=",counts,
			" prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadows=",root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" video_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
		root.disable_3d=true
		game.command(KEY_E)
		for i in 70:game.move(1./60.)
		assert(not car.occupied)
	unload_current_scene()
	for i in 8:await process_frame
	OS.delay_msec(230)
	print("CABIN_RENDER_PASS")
	quit()
