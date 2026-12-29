extends SceneTree
## No readback. Compare against the same script copied to the frozen worktree. One city per process.
func _initialize(): call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	demo.player.set_physics_process(false)
	for i in [int(OS.get_cmdline_user_args()[-1])]:
		assert(city.travel(i))
		var start: Vector3 = demo.player.position
		if i==8: start = city.point(i)+Vector3(0,1,15)
		var target := start+Vector3(6.,2.8,-16.)
		if "--dense" in OS.get_cmdline_user_args():
			if i==8:
				start = city.point(i)+Vector3(-14.,1.,39.)
				target = city.point(i)+Vector3(-9.,7.,20.)
			elif i==9:
				start = city.point(i)+Vector3(18.,1.,300.)
				target = city.point(i)+Vector3(33.,3.,300.)
			elif i==1:
				start = city.point(i)+Vector3(0.,1.,20.)
				target = city.point(i)+Vector3(4.8,1.45,45.)
			elif i==10:
				city.night_city.visit(1)
				start = Vector3(16143.,1.,21.)
				target = Vector3(16150.,2.,20.)
			elif i==0:
				start = Vector3(0.,1.,109.)
				target = Vector3(-36.,1.,98.)
		demo.player.position = start
		city.stream(start)
		if "--saloon" in OS.get_cmdline_user_args():
			city.chapter.clock = 0.
			start = Vector3(7990.,10.37,26.)
			demo.player.camera.global_position = start
			target = Vector3(7991.2,10.,21.)
		demo.player.camera.look_at(target)
		for frame in (4 if "--quick" in OS.get_cmdline_user_args() else 7): await RenderingServer.frame_post_draw
		var samples := []
		var cpu := []
		for j in (6 if "--quick" in OS.get_cmdline_user_args() else 12):
			var t := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			cpu.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1e3)
			samples.append((Time.get_ticks_usec()-t)/1000.)
		samples.sort()
		cpu.sort()
		var stream := Viewport.RENDER_INFO_TYPE_VISIBLE
		print("POINT ",i," ",start," draws=",root.get_render_info(stream,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(stream,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" static=",snapped(OS.get_static_memory_usage()/1048576.,.1),
			" video=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" ms=",samples[(samples.size()-1)>>1]," p95=",samples[-1]," physics_ms=",cpu[(cpu.size()-1)>>1])
	# Let audio and the render thread retire streams after the counters.
	demo.queue_free()
	for frame in 6: await process_frame
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
