extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/aurelia_profile.gd -- --touch
const VIEWS := [
	["exchange",Vector3(0,1,12),Vector3(28,23,-29),false,false],
	["storm",Vector3(0,1,-42),Vector3(1,4,-74),true,true],
	["aerial",Vector3(-32,101,40),Vector3(42,48,-45),false,false],
	["copper",Vector3(394,1,4),Vector3(429,10,-29),false,false],
	["cafe",Vector3(371,1,25),Vector3(379,2,31),true,true],
	["gallery",Vector3(429,1,24),Vector3(429,2,32),true,false],
	["garden",Vector3(0,5,410),Vector3(29,26,371),false,false],
	["cape",Vector3(390,42,432),Vector3(429,69,371),true,false],
]
const SAMPLES := 21

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("city_profile requires a graphics device")
		quit(2)
		return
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
	demo.transit.toggle()
	demo.transit.choose(8)
	if demo.transit.opened or not demo.districts.aurelia:
		push_error("Unreachable Aurelia")
		quit(1)
		return
	demo.player.set_physics_process(false)
	var home: Vector3 = demo.districts.point(8)
	var chapter = demo.districts.chapter
	for view in VIEWS:
		chapter.lighting(view[3],false)
		chapter.set_rain(view[4],false)
		demo.player.position = home+view[1]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+view[2])
		for i in 12: await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in SAMPLES:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.)
		samples.sort()
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		var probe := root.get_texture().get_image()
		probe.resize(32,18,Image.INTERPOLATE_LANCZOS)
		var mean := 0.
		for x in 32:
			for y in 18: mean += probe.get_pixel(x,y).get_luminance()/576.
		if mean<.005 or mean>.995:
			push_error("Invalid frame "+view[0])
			quit(1)
			return
		print(view[0]," luma=",snapped(mean,.001)," ",root.size,
			" draws=",root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadow=",root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" static_MiB=",snapped(OS.get_static_memory_usage()/1048576.,.1),
			" video_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" median_ms=",samples[SAMPLES>>1]," p95_ms=",samples[ceili(.95*SAMPLES)-1])
	# Base versions have no midday control. Exercise the new lighting at
	# the same cape coordinates after recording the eight comparable views.
	if chapter.has_method("cycle_time"):
		chapter.cycle_time()
		for i in 12: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.resize(32,18,Image.INTERPOLATE_LANCZOS)
		var midday := 0.
		for x in 32:
			for y in 18: midday += image.get_pixel(x,y).get_luminance()/576.
		print("CAPE DAY ",snapped(midday,.001))
		if not chapter.daytime or midday<.005 or midday>.995:
			push_error("Invalid daylight")
			quit(1)
			return
	quit(0)
