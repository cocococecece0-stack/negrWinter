extends SceneTree
## Supply the absolute path of this script in both checkouts. Stand in the
## unmodified player capsule (0.9 m) and retain the +0.65 m camera and 72° FOV.
## Origin is the canal centre. Final column is the existing F6 sky preset.
const VIEWS := [
	["silk", Vector3(34.37,.81,31.24), Vector3(34,1.32,30), 2],
	["press", Vector3(-67.12,.81,-27.61), Vector3(-66,1.24,-30), 2],
	["optics", Vector3(118.83,.81,-33.41), Vector3(118,1.33,-35), 2],
	["rotors", Vector3(217.3,.81,31.7), Vector3(218,1.27,30), 0],
	["arcade", Vector3(69.3,.81,-21.35), Vector3(74.2,1.88,-24.4), 0],
	["cafe", Vector3(-31.8,.81,-18.56), Vector3(-29.9,.85,-20.3), 2],
	["tea", Vector3(-22.2,.81,-296.7), Vector3(-20.12,1.75,-294), 0],
	["garden", Vector3(-16.9,.81,-304.35), Vector3(-19.9,1.1,-307.55), 2],
	["platform", Vector3(6.1,.81,291.9), Vector3(9.4,3.55,295), 2],
	["pier", Vector3(5.06,.81,293.5), Vector3(3.6,1.42,295), 1],
	["glass", Vector3(10.25,8.91,34.56), Vector3(12.72,9.12,36.99), 2],
	["car", Vector3(8.3,8.92,32), Vector3(8.95,9.18,34.7), 2],
	["upholstery", Vector3(7.5,8.92,33.41), Vector3(9,8.84,34.49), 0],
	["strap", Vector3(8.3,8.92,32), Vector3(8.82,10.14,33.46), 1],
	["river", Vector3(-74,.81,-7.85), Vector3(-72.3,1.32,-6.56), 2],
	["infusion", Vector3(-20.16,.81,-295.18), Vector3(-20,1.14,-294.18), 2],
	["watch", Vector3(8.86,1.01,24.45), Vector3(8,4.89,26.69), 1],
	["night", Vector3(-30,.81,-300), Vector3(-20,2.47,-297), 1],
]
const HUB := Vector3(12000,0,0)

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("Use a real renderer for paired captures")
		quit(2)
		return
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3, "aurelia_ending":"send", "xinhai_canal":3,
		"xinhai_grid":7, "xinhai_ports":15, "xinhai_yards":3},true)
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
	var output := OS.get_environment("XINHAI_SHOTS")
	var subset := OS.get_environment("XINHAI_VIEWS").split(",",false)
	var count := maxi(1,int(OS.get_environment("XINHAI_SAMPLES")))
	var warmup := maxi(5,int(OS.get_environment("XINHAI_WARMUP")))
	var camera: Camera3D = demo.player.camera
	var measured := 0
	print("DEVICE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method(),
		" touch=",demo.districts.Visual.mobile()," res=",root.size," fov=",camera.fov," samples=",count," warmup=",warmup)
	for view in VIEWS:
		if not subset.is_empty() and view[0] not in subset: continue
		demo.districts.line.set_sky(view[3])
		demo.player.position = HUB+view[1]
		demo.districts.stream(demo.player.position)
		camera.look_at(HUB+view[2])
		for i in warmup: await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in count:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.)
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		var metrics := {"view":view[0],"eye":str(camera.global_position-HUB),"sky":view[3],
			"draws":root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"primitives":root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			"shadow":root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			"static_MiB":snapped(OS.get_static_memory_usage()/1048576.,.1),
			"video_MiB":snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			"samples_ms":Array(samples)}
		samples.sort()
		metrics["median_ms"] = samples[count>>1]
		metrics["p95_ms"] = samples[ceili(.95*count)-1]
		var pixels := root.get_texture().get_image()
		if not output.is_empty() and pixels.save_png(output.path_join(view[0]+".png"))!=OK:
			push_error("Could not save "+view[0])
			quit(2)
			return
		pixels.resize(32,18,Image.INTERPOLATE_LANCZOS)
		var mean := 0.
		for x in 32:
			for y in 18: mean += pixels.get_pixel(x,y).get_luminance()/576.
		if mean<.005 or mean>.995:
			push_error("Invalid frame "+view[0])
			quit(1)
			return
		metrics["luma"] = snapped(mean,.001)
		print("MEASURE ",JSON.stringify(metrics))
		measured += 1
	if measured==0 or (not subset.is_empty() and measured!=subset.size()):
		push_error("Unknown view")
		quit(2)
		return
	print("PASS: Xinhai world captures ",measured)
	quit()
