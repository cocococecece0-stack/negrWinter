extends SceneTree
## Run this same file against base and head. Pass -- --touch and optionally
## set NORTH_CAPTURES to an existing directory for unmodified viewport PNGs.
const VIEWS := [
	["street",0,Vector3(-4.2,1.03,20.6),Vector3(-12,3.4,47),0],
	["entry",0,Vector3(-20.1,1,37.8),Vector3(-24.7,1.85,35.3),0],
	["night",0,Vector3(-5,1,42),Vector3(-23,5.6,32),1],
	["snow",0,Vector3(-8.6,1.0,58),Vector3(-17.5,3.7,70.5),2],
	["avenue",0,Vector3(7.85,1.02,86),Vector3(-1,5.3,55),0],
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
	for view in VIEWS:
		if view == VIEWS[0]:
			demo.transit.toggle()
			demo.transit.choose(0)
		assert(demo.districts.district == 0 and not demo.transit.opened)
		demo.player.set_physics_process(false)
		demo.get_node("Weather").set_weather(view[4])
		demo.player.position = view[2]
		demo.player.rotation = Vector3.ZERO
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(view[3])
		for i in 7: await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in SAMPLES:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.)
		samples.sort()
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		print(view[0]," ",root.size,
			" draws=",root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadow=",root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" static_MiB=",snapped(OS.get_static_memory_usage()/1048576.,.1),
			" video_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" median_ms=",samples[SAMPLES>>1]," p95_ms=",samples[ceili(.95*SAMPLES)-1])
		var out := OS.get_environment("NORTH_CAPTURES")
		if not out.is_empty():
			var result := root.get_texture().get_image().save_png(out.path_join(view[0]+".png"))
			if result != OK:
				quit(3)
				return
	quit(0)
