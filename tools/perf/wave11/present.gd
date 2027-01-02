extends "res://tools/perf/wave9_slot6_route.gd"
## Real Vulkan presentations on software CI. Between the named frames only,
## skip presentation (--disable-render-loop); these are NOT launch or FPS data.
func draw(tag:String):
	var start:=Time.get_ticks_usec()
	RenderingServer.force_draw(true,1./30.)
	RenderingServer.force_sync()
	var elapsed:=Time.get_ticks_usec()-start
	var camera:=root.get_camera_3d()
	var id:=root.get_viewport_rid()
	print("PRESENT ",tag," us=",elapsed," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" vram=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		" render_cpu_ms=",RenderingServer.viewport_get_measured_render_time_cpu(id),
		" gpu_ms=",RenderingServer.viewport_get_measured_render_time_gpu(id),
		" eye=",camera.global_transform if camera else Transform3D.IDENTITY," fov=",camera.fov if camera else 0.)
	await process_frame

func open_world():
	if change_scene_to_file(SHELL)!=OK:return false
	await scene_changed
	await draw("shell")
	if not await wait_for(func():return settled(SHELL) and is_instance_valid(current_scene.front)):return false
	await draw("title")
	await press("new")
	await press("confirm")
	if not await wait_for(func():return settled(ATLAS) and current_scene.ready_to_play):return false
	await draw("atlas")
	for i in 6:await physics_frame
	if current_scene.ui.menu!="" or paused:return false
	current_scene.ui.touch.press(KEY_M)
	current_scene.ui.touch.press(KEY_8)
	if not await wait_for(func():return settled(SHELL)):return false
	await draw("transfer")
	if not await wait_for(func():return settled(FIELD) and current_scene.has_node("Mission")):return false
	await draw("field_first")
	for i in 44:await physics_frame
	var g=current_scene
	if not g.player.is_on_floor() or g.districts.tiles.size()!=25:return false
	print("FIELD_VIEW ",g.player.global_position," mode=",g.get_node("Weather").mode," seed=14019")
	for i in 5:await draw("settled"+str(i))
	print("DIAG ",load("res://native/interface/acceptance.gd").report().replace("\n"," | "))
	return g.world.save_world()

func run():
	if not OS.is_debug_build() or "--disposable" not in args or DisplayServer.get_name()=="headless" or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	Engine.physics_ticks_per_second=30
	seed(14019)
	print("DEVICE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",root.size)
	check(await open_world(),"real Vulkan journey")
	if current_scene:unload_current_scene()
	for i in 16:await process_frame
	print("W11_VIEW ",errors)
	quit(int(not errors.is_empty()))
