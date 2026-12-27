extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/xinhai_profile.gd -- --touch
const VIEWS := [
	["bridge",Vector3(0,1,3),Vector3(0,4,20)],
	["ferry",Vector3(21,2,13),Vector3(26,1,7)],
	["quay",Vector3(37,2,12),Vector3(-3,5,16)],
	["gallery",Vector3(26,1,27),Vector3(29,2,36)],
	["express",Vector3(8,2,21),Vector3(8,8,34)],
	["skyline",Vector3(60,76,86),Vector3(8,40,-30)],
	["gardens",Vector3(0,2,-300),Vector3(-21,7,-312)],
	["yard",Vector3(1,2,300),Vector3(24,6,307)],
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
	demo.transit.choose(9)
	if demo.transit.opened or not demo.districts.xinhai:
		push_error("Unreachable Xinhai")
		quit(1)
		return
	demo.player.set_physics_process(false)
	var home: Vector3 = demo.districts.point(9)
	for view in VIEWS:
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
	# No additional files or screenshots. Validate all post-change presets.
	var line = demo.districts.line
	if line.has_method("set_sky"):
		demo.player.position = home+VIEWS[2][1]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+VIEWS[2][2])
		var levels := []
		for mode in [1,2,3,0]:
			line.set_sky(mode)
			for i in 24: await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.resize(32,18,Image.INTERPOLATE_LANCZOS)
			var value := 0.
			for x in 32:
				for y in 18: value += image.get_pixel(x,y).get_luminance()/576.
			print("SKY ",mode," luma=",snapped(value,.001))
			levels.append(value)
		if levels.min()<.005 or levels.max()>.995 or levels[0]>=levels[1]:
			push_error("Invalid Xinhai sky cycle")
			quit(1)
			return
	quit(0)
