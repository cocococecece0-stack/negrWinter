extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/noctis_profile.gd -- --touch
# Label, active court and two positions relative to Noctis.HUB.
const VIEWS := [
	["court",0,Vector3(0,1,32),Vector3(0,6,8)],
	["rift",2,Vector3(204,1,6),Vector3(200,7,-34)],
	["belfry",1,Vector3(111,1,21.5),Vector3(150,18,21.5)],
	["archive",1,Vector3(150,33,-31),Vector3(150,37,-51)],
	["dome",1,Vector3(150,33,61),Vector3(150,38,85)],
	["crown",1,Vector3(139,65,12),Vector3(104,60,-22)],
	["market",0,Vector3(9,1,61),Vector3(2,6,83)],
	["bridge",1,Vector3(135,1,70),Vector3(101,6,74)],
	["lamps",0,Vector3(2,1,82),Vector3(0,4,94)],
	["clock",1,Vector3(98,1,82),Vector3(100,4,94)],
	["press",2,Vector3(202,1,82),Vector3(200,4,94)],
]
const SAMPLES := 21

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("noctis_profile requires a graphics device")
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
	demo.world.progress.merge({"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	demo.transit.choose(10)
	if demo.transit.opened or not demo.districts.night_city:
		push_error("Unreachable Noctis")
		quit(1)
		return
	demo.player.set_physics_process(false)
	var night = demo.districts.night_city
	var home: Vector3 = night.HUB
	for view in VIEWS:
		night.visit(view[1])
		demo.player.position = home+view[2]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+view[3])
		for i in 12: await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in SAMPLES:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.)
		samples.sort()
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		var raw := root.get_texture().get_image()
		var output := OS.get_environment("CAPTURE_DIR")
		if output.is_empty() or raw.save_png(output + "/" + str(view[0]) + ".png") != OK:
			push_error("Unable to save frame " + str(view[0]))
			quit(3)
			return
		var probe := raw.duplicate() as Image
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
