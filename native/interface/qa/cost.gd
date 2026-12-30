extends SceneTree
## Run against both revisions with the same flags, resolution and empty
## XDG_DATA_HOME. Only the host 3D pass is disabled. The map renders normally.
func _initialize(): call_deferred("_run")

func stats(a: Array) -> Array:
	var q:=a.duplicate()
	q.sort()
	return [q[(q.size()-1)/2],q[ceili(q.size()*.95)-1],q[-1]]

func linux_memory() -> Vector2i:
	var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
	var value:=Vector2i(-1,-1)
	if not f: return value
	while not f.eof_reached():
		var line:=f.get_line()
		if line.begins_with("VmRSS:"): value.x=line.get_slice(":",1).to_int()
		if line.begins_with("Threads:"): value.y=line.get_slice(":",1).to_int()
	return value

func _run():
	root.disable_3d=true
	var flags:=OS.get_cmdline_user_args()
	assert("--disposable" in flags and "--interactive" in flags and not OS.get_environment("XDG_DATA_HOME").is_empty())
	print("BUILD ",Engine.get_version_info().string," ",flags[-1]," ",RenderingServer.get_current_rendering_method()," ",DisplayServer.get_name()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 7: await process_frame
	var hub=current_scene.ui.hub
	assert(paused and hub.page=="title")
	var openings:=[]
	var builds:=[]
	var motion:=[]
	var calls:=[]
	var triangles:=[]
	var gpu:=[]
	var nodes:=[]
	var heap:=[]
	var rss:=[]
	var threads:=[]
	var resources:=[]
	var n:=21
	for i in n:
		var before:=Time.get_ticks_usec()
		hub.go("world")
		await RenderingServer.frame_post_draw
		var board=hub.preview.board
		assert(board.world_3d!=current_scene.get_world_3d())
		builds.append(board.build_us)
		openings.append(Time.get_ticks_usec()-before)
		if i==0: print("COLD_US ",openings[0]," build=",builds[0])
		var ticks:=12 if i in [0,1,19] else 2
		for j in ticks:
			var t:=Time.get_ticks_usec()
			hub.map_center+=Vector2(23.,11.)
			hub.map_range*=.94
			hub.queue_redraw()
			await RenderingServer.frame_post_draw
			if i>0: motion.append(Time.get_ticks_usec()-t)
			calls.append(board.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
			triangles.append(board.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			gpu.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
		hub.go("title")
		for k in 3: await process_frame
		assert(hub.preview==null and hub.find_children("*","SubViewport",true,false).is_empty())
		nodes.append(get_node_count())
		heap.append(OS.get_static_memory_usage())
		var sample:=linux_memory()
		rss.append(sample.x)
		threads.append(sample.y)
		resources.append(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	print("POST_CLOSE RSS_KiB=",stats(rss)," threads=",stats(threads)," resources=",stats(resources)," first/last=",rss[0],"/",rss[-1]," thread first/last=",threads[0],"/",threads[-1])
	print("COST 21 p50/p95/max warm_us=",stats(openings.slice(1))," build_us=",stats(builds.slice(1))," motion_us=",stats(motion),
		" map_calls=",stats(calls)," prim=",stats(triangles)," video_bytes=",stats(gpu)," nodes_after=",stats(nodes)," heap_after=",stats(heap))
	current_scene.queue_free()
	for i in 6: await process_frame
	quit()
