extends SceneTree
## One fixed camera path for both PR50 and the new branch. Coordinates are
## the camera eye (not the character capsule) in metres relative to Xinhai.
## Pass this same script by absolute path when profiling an older checkout.
const VIEWS := [
	["bund",Vector3(-42,1.68,-13),Vector3(-21,6,-26),2],
	["arcade",Vector3(-37,1.65,-21),Vector3(-25,3,-25),1],
	["ferry",Vector3(36,1.63,15),Vector3(24,5,26),3],
	["lock",Vector3(-58,45,8),Vector3(7,23,-32),0],
	["porcelain",Vector3(-68,1.65,-17),Vector3(-78,4.5,-26),2],
	["silk",Vector3(119,1.64,14),Vector3(131,5,26),1],
	["gallery",Vector3(177,1.64,21),Vector3(169,3,25),2],
	["gardens",Vector3(-4,2.8,-294),Vector3(-11,13,-323),2],
	["north",Vector3(36,1.65,-311),Vector3(21,4,-316),3],
	["station",Vector3(1,12.4,-286),Vector3(9,10,-302),0],
	["shipyard",Vector3(-40,4.3,303),Vector3(-24,12,319),2],
	["south",Vector3(-2,12.1,313),Vector3(14,11,290),1],
	["shop",Vector3(73.3,1.6,87.3),Vector3(77,2.35,83.7),2],
	["street",Vector3(-108,1.68,-99),Vector3(-127,8,-118),0],
	["east",Vector3(146,10,-186),Vector3(173,22,-226),3],
	["west",Vector3(-150,22,167),Vector3(-179,30,172),2],
	["masonry",Vector3(-143.3,3.3,67),Vector3(-138,5,71),2],
	["canal",Vector3(70,12,2),Vector3(135,14,-16),0],
	["crowns",Vector3(-164,80,89),Vector3(-215,31,28),2],
	["skyline",Vector3(51,72,65),Vector3(-48,37,-83),1],
]
const SAMPLES := 21

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("Facade profile requires a graphics device")
		quit(2)
		return
	seed(901)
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
	var camera: Camera3D = demo.player.camera
	var target := OS.get_environment("FACADE_FRAMES")
	var quick := OS.get_environment("FACADE_DRAFT")=="1"
	var only := OS.get_environment("FACADE_VIEWS").split(",",false)
	print("PROFILE ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name(),
		" ",RenderingServer.get_current_rendering_method()," ",root.size," touch=",demo.districts.Visual.mobile(),
		" quality=",demo.districts.Visual.selected()," samples=",1 if quick else SAMPLES)
	var count := 0
	for view in VIEWS:
		if only.size() and not view[0] in only: continue
		demo.districts.line.sky.select(view[3])
		demo.player.position = home+view[1]-Vector3.UP*.72
		demo.districts.stream(demo.player.position)
		camera.global_position = home+view[1]
		camera.look_at(home+view[2])
		for i in (5 if quick else 12): await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in (1 if quick else SAMPLES):
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.)
		samples.sort()
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		var probe := root.get_texture().get_image()
		if target and probe.save_png(target.path_join(view[0]+".png"))!=OK:
			quit(3)
			return
		probe.resize(32,18,Image.INTERPOLATE_LANCZOS)
		var mean := 0.
		for x in 32:
			for y in 18: mean += probe.get_pixel(x,y).get_luminance()/576.
		if mean<.005 or mean>.995 or camera.global_position.distance_to(home+view[1])>.01:
			push_error("Invalid frame or moved camera "+view[0]+" at "+str(camera.global_position-home))
			quit(1)
			return
		print(view[0]," luma=",snapped(mean,.001),
			" draws=",root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadow=",root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" static_MiB=",snapped(OS.get_static_memory_usage()/1048576.,.1),
			" video_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" texture_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,.1),
			" median_ms=",samples[samples.size()>>1]," p95_ms=",samples[ceili(.95*samples.size())-1])
		count += 1
	quit(0 if count>0 and (only.is_empty() or count==only.size()) else 4)
