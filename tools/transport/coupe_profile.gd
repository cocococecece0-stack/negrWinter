extends SceneTree
## Counters only. Use identical camera matrices after operating the touch door.
func _initialize(): call_deferred("_run")

func _run():
	var game = load("res://native/main.tscn").instantiate()
	game.args.append("--mesh-inventory")
	root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var car = game.car
	game.hero.position = car.position+Vector3.LEFT*2.35
	game.ui.touch.refresh()
	game.ui.touch.press(KEY_E)
	for i in 62: game.move(1./60.)
	assert(car.occupied and not car.swinging)
	for inside in [false,true]:
		if inside: game.command(KEY_C)
		assert(car.cockpit==inside)
		game.drive(1./60.,Vector3.ZERO,true,false)
		var at := car.to_global(Vector3(-.35,1.121,.045)) if inside else Vector3(3.5,2.88,28.7)
		game.cam.position = at
		if not inside: game.cam.look_at(Vector3(3.5,1.18,20.))
		for frame in 7: await RenderingServer.frame_post_draw
		var samples := []
		for j in 12:
			var t := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-t)/1000.)
		samples.sort()
		var stream := Viewport.RENDER_INFO_TYPE_VISIBLE
		print("POINT GT ",at," draws=",root.get_render_info(stream,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(stream,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" video=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" ms=",samples[5]," p95=",samples[-1])
	game.queue_free()
	for tick in 4: await process_frame
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
