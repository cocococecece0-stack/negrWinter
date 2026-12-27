extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Optional YARD_FRAMES points to an existing local directory for diagnostic frames.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/xinhai_shipyard_profile.gd -- --touch
const VIEWS := [
	["arrival",Vector3(1,2,300),Vector3(24,6,307),0],
	["freight",Vector3(16,.82,300),Vector3(31,3,304),2],
	["pendant",Vector3(22,.82,301),Vector3(24,1.36,298.65),2],
	["rain",Vector3(28,.82,300),Vector3(36,2,305.5),3],
	["shop",Vector3(-4,.82,300),Vector3(-21,4,296),2],
	["docks",Vector3(-25,.82,300),Vector3(-16,2,306),0],
	["night",Vector3(-10,.82,301),Vector3(-26,3,296),1],
	["crane",Vector3(-5,.82,307),Vector3(0,15,326),2],
]
const INSPECTION := [
	["controls",Vector3(23.79,1.37,299.65),Vector3(24,1.17,298.65),2],
	["service",Vector3(22.68,.76,300.13),Vector3(23.91,.80,298.65),0],
	["watch",Vector3(24.49,1.11,299.98),Vector3(24,1.17,298.65),1],
	["transfer",Vector3(18,.82,301),Vector3(30,3,299),2],
	["wet",Vector3(26,.65,300),Vector3(36,1.6,305),3],
	["truck",Vector3(-13.2,.92,303.1),Vector3(-17,1.24,307),1],
]
const SAMPLES := 17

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
	var views := INSPECTION if OS.get_environment("YARD_INSPECT")=="1" else VIEWS
	for view in views:
		demo.districts.line.sky.select(view[3])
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
		var target := OS.get_environment("YARD_FRAMES")
		if target and probe.save_png(target+"/"+view[0]+".png")!=OK:
			quit(3)
			return
		if OS.get_environment("YARD_REVIEW")=="1":
			var preview := probe.duplicate() as Image
			preview.resize(384,216,Image.INTERPOLATE_LANCZOS)
			var jpeg := Marshalls.raw_to_base64(preview.save_jpg_to_buffer(.78))
			for offset in range(0,jpeg.length(),2048):
				print("YARD_FRAME ",view[0]," ",jpeg.substr(offset,2048))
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
