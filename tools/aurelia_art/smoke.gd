extends SceneTree
## Two fixed cameras, render counters only. No viewport readback.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/aurelia_art/smoke.gd -- --touch
const VIEWS := [
	["exchange",Vector3(0,1,12),Vector3(28,23,-29),false,false],
	["storm",Vector3(0,1,-42),Vector3(1,4,-74),true,true],
]
const SAMPLES := 5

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
		for i in 5: await RenderingServer.frame_post_draw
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
	quit(0)
