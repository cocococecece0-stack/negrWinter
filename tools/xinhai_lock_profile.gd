extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/xinhai_lock_profile.gd -- --touch
const VIEWS := [
	["quay",Vector3(-42,1,-12),Vector3(-22,5,-25),0],
	["shop",Vector3(-21,1,-18),Vector3(-29,3,-25),2],
	["cross",Vector3(1,1,5),Vector3(-24,10,-25),2],
	["ferry",Vector3(19,1,12),Vector3(32,3,6),3],
	["arcade",Vector3(-37,1,-21),Vector3(-20,3,-25),1],
	["hall",Vector3(26,1,19),Vector3(26,2,29),1],
	["roof",Vector3(-60,76,6),Vector3(0,30,0),2],
	["rain",Vector3(-42,1,-12),Vector3(-22,5,-25),3],
]
const SAMPLES := 11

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
	var home := Vector3(12000,0,0)
	for view in VIEWS:
		demo.districts.line.set_sky(view[3])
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
		if view[0] in ["quay","arcade","cross","shop"] and RenderingServer.get_current_rendering_method()=="mobile":
			probe.resize(544,306,Image.INTERPOLATE_LANCZOS)
			print("CHECK_",view[0]," ",Marshalls.raw_to_base64(probe.save_jpg_to_buffer(.86)))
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
	quit(0)
