extends "res://tools/life/expedition.gd"
## Copy this file alone to PR105. No screenshots, no render target readback.
const PLACES := {
	0:[["02",Vector3(12.93,0,-1.76),Vector3(12.49,1.52,-2.92)],["03",Vector3(0,0,-4.4),Vector3(1.42,1.52,-4.4)]],
	8:[["09",Vector3(7973.87,0,430.38),Vector3(7972.124,1.137,431.5)],["15",Vector3(8374,0,29.45),Vector3(8375.45,.774,29.45)]],
	9:[["17",Vector3(12003.37,0,7.42),Vector3(12006.81,-.65,8.6)],["19",Vector3(12032,0,-18.89),Vector3(12032,.86,-20.3)]],
	10:[["25",Vector3(16084.98,0,86.76),Vector3(16082.77,1.14,86.7)],["29",Vector3(16215.41,0,92.56),Vector3(16217.2,1.212,93.41)]]
}

func _run():
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not args.has("--life-test"):
		quit(2)
		return
	# Enter the same production expedition without retaining the title's
	# vehicle resources in the software Vulkan process. The route runner
	# independently tests the actual title -> M -> 8 transition.
	root.disable_3d = true
	if "--fast" in args:
		var config := ConfigFile.new()
		config.set_value("graphics","quality",2)
		config.save("user://tide.cfg")
	demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	p = demo.player
	city = demo.districts
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	if demo.transit.opened: demo.transit.toggle()
	var region := int(args[-1])
	assert(city.travel(region))
	if region==0:
		demo.interiors.interact("morozov/north/demo/shop/door")
		p.life.climate.clock.advance(p.life.climate.state,0,false,474.)
	for row in PLACES[region]:
		if region==8: city.chapter.visit(2 if row[0]=="09" else 1)
		if region==10: city.night_city.visit(1 if row[0]=="25" else 2)
		await spawn(row[1])
		aim_at(row[2])
		await ticks(20)
		print("CAMERA ",row[0]," ",p.camera.global_position)
		if DisplayServer.get_name()=="headless":
			await _physics_sample(row[0])
			continue
		if "--near" in args: p.camera.far = 7.
		root.disable_3d = false
		for i in 6: await RenderingServer.frame_post_draw
		var samples := []
		var physics := []
		var calls := []
		var primitives := []
		for i in 12:
			var t := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-t)/1000.)
			physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
			calls.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
			primitives.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		for series in [samples,physics,calls,primitives]: series.sort()
		print("POINT ",row[0]," ",p.camera.global_position," calls ",calls[5]," primitives ",primitives[5],
			" video ",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" static ",snapped(OS.get_static_memory_usage()/1048576.,.1)," ms ",samples[5]," physics_ms ",physics[5],
			" sets ",p.life.get_child_count()," live ",p.life.citizens.live.size()," bodies ",p.life.pool.active_count())
		root.disable_3d = true
	demo.queue_free()
	for i in 6: await process_frame
	quit()

# Measure the whole physics pass, not just this feature. Wall time at the
# physics_frame -> process_frame boundary, one fixed step per iteration.
func _physics_sample(id: String):
	var samples := []
	var initial: int = demo.world.next_event_id
	for i in 180:
		await physics_frame
		var start := Time.get_ticks_usec()
		await process_frame
		samples.append(Time.get_ticks_usec()-start)
	samples.sort()
	print("CPU ",id," p50_us ",samples[89]," p95_us ",samples[170],
		" static_MiB ",snapped(OS.get_static_memory_usage()/1048576.,.01)," nodes ",get_node_count(),
		" sets ",p.life.get_child_count()," live ",p.life.citizens.live.size()," active_props ",p.life.pool.active_count(),
		" new_events ",demo.world.next_event_id-initial)
