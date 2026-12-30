extends SceneTree
## Rain queue in main. Use an empty XDG_DATA_HOME and -- --fleet-profile [--touch].
func _initialize(): call_deferred("_run")

func _run():
	if "--fleet-profile" not in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists("user://tide.cfg"):
		quit(2)
		return
	root.disable_3d = true
	seed(103)
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	print("CONFIG ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",root.size," touch ",game.mobile)
	var car = game.car
	game.weather = 0
	game.atmosphere()
	var traffic := Node3D.new()
	game.add_child(traffic)
	var street = preload("res://native/transport/garage/street.gd")
	for i in 8:
		var node := MeshInstance3D.new()
		traffic.add_child(node)
		var shell = street.new(street.Exchange[i%7],game.mobile,Color("547479"),4.9)
		shell.mount(node,true)
		shell.finish.set_shader_parameter("snow",0.)
		shell.finish.set_shader_parameter("braking",1.)
		node.position = Vector3(-3.42 if i%2 else 3.42,.004,14.-6.4*floori(i*.5))
		node.rotation.y = PI if i%2 else 0.
	for id in [0]:
		if id:
			car.park()
			car.Catalog.mount(car,id)
		game.hero.position = car.to_global(Vector3(-2.35,0.,car.spec.seat.z-.064))
		game.command(KEY_E)
		for i in 85: game.move(1./60.)
		assert(car.occupied and not car.swinging)
		for inside in [false,true]:
			traffic.visible = not inside
			if car.cockpit!=inside: game.command(KEY_C)
			game.drive(1./60.,Vector3.ZERO,true,false)
			for i in 60: game.drive(1./60.,Vector3.ZERO,true,false)
			if not inside:
				game.cam.position = Vector3(3.5,2.88,29.78)
				game.cam.look_at(Vector3(3.5,1.18,20.))
			root.disable_3d = false
			for i in 8: await RenderingServer.frame_post_draw
			var data := [[],[],[],[],[],[]]
			for i in 24:
				var t := Time.get_ticks_usec()
				game.drive(1./60.,Vector3.ZERO,true,false)
				data[5].append(Time.get_ticks_usec()-t)
				if not inside:
					game.cam.position = Vector3(3.5,2.88,29.78)
					game.cam.look_at(Vector3(3.5,1.18,20.))
				await RenderingServer.frame_post_draw
				data[0].append((Time.get_ticks_usec()-t)/1000.)
				data[1].append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
				data[2].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				data[3].append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
				data[4].append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			var report := []
			for a in data:
				a.sort()
				report.append([snapped((a[11]+a[12])*.5,.001),snapped(a[22],.001)])
			print("SAMPLE ",car.spec.key," cabin ",inside," eye ",game.cam.position," frame/CPU/GPU ms, draws, prim, drive us ",report," video MiB ",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1))
			root.disable_3d = true
	game.queue_free()
	for i in 6: await process_frame
	OS.delay_msec(180)
	quit()
