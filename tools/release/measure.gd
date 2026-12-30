extends SceneTree
## Use a new XDG_DATA_HOME, fixed sixty ticks and the same viewport on both revisions.
const Stats = preload("stats.gd")
const POINTS = {
	0:[Vector3(0,1,109),Vector3(-36,1,98)],
	8:[Vector3(7986,1,39),Vector3(7991,7,20)],
	9:[Vector3(12018,1,300),Vector3(12033,3,300)],
	10:[Vector3(16143,1,21),Vector3(16150,2,20)]
}
func _initialize(): call_deferred("run")

func run():
	var args := OS.get_cmdline_user_args()
	if not args.has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	seed(9901)
	# Defer 3D until the selected district is live. Entry timing is CPU-side only.
	root.disable_3d = true
	var zone := int(args[-1])
	var started := Time.get_ticks_usec()
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for f in 4: await process_frame
	var game = current_scene
	assert(game.ready_to_play)
	var launch := Time.get_ticks_usec()-started
	game.command(KEY_M)
	game.command(KEY_8)
	for f in 4: await process_frame
	var demo = current_scene
	assert(demo.has_node("Mission"))
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7}, true)
	var p = demo.player
	var t := Time.get_ticks_usec()
	assert(city.travel(zone))
	if zone==0: demo.get_node("Weather").set_weather(2)
	if zone==8: city.chapter.set_rain(true,false)
	if zone==10: city.night_city.visit(1)
	p.set_physics_process(false)
	p.position = POINTS[zone][0]
	city.stream(p.position)
	p.camera.look_at(POINTS[zone][1])
	var travel := Time.get_ticks_usec()-t
	print("SETUP ",zone," ",root.size," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," launch_us=",launch," travel_us=",travel," eye=",p.camera.global_position)
	Stats.sample("setup")
	var seam := args.has("--seam")
	if seam:
		# Deliberate sub-metre jitter across a half-cell boundary, followed by a real crossing.
		var changed := 0
		var origin := float(city.center.x)*100.
		for i in 24:
			var prev: Vector2i = city.center
			p.position.x = origin+(49.9 if i%2==0 else 50.1)
			t = Time.get_ticks_usec()
			city.stream(p.position)
			changed += int(city.center!=prev)
			print("SEAM,",zone,",",i,",",Time.get_ticks_usec()-t,",",int(city.center!=prev))
			assert(city.tiles.size()==25)
			await process_frame
		p.position.x=origin+55.
		city.stream(p.position)
		assert(city.center.x==roundi(origin/100.)+1)
		print("SEAM_TOTAL ",changed)
		if args.has("--require-stable"): assert(changed==0)
	else:
		root.disable_3d = false
		assert(RenderingServer.get_current_rendering_method()==("mobile" if args.has("--touch") else "forward_plus"))
		for frame in range(-7,12):
			t = Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var dt := Time.get_ticks_usec()-t
			var kind := Viewport.RENDER_INFO_TYPE_VISIBLE
			print("FRAME,",zone,",",frame,",",dt,",",root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				",",root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				",",root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				",",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
				",",Performance.get_monitor(Performance.TIME_PROCESS)*1e6,
				",",Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1e6,
				",",OS.get_static_memory_usage(),",",Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				",",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),",",Stats.rss_kib())
	demo.queue_free()
	var until := Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	Stats.sample("unload")
	print("MEASURE_DONE ",zone)
	quit()
