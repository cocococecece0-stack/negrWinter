extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/photo_profile.gd -- --touch
const VIEWS := [
	["entry",0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6)],
	["copper",8,Vector3(394,1,4),Vector3(429,10,-29)],
	["cafe",8,Vector3(371,1,25),Vector3(379,2,31)],
	["bridge",9,Vector3(0,1,3),Vector3(0,4,20)],
	["quay",9,Vector3(37,2,12),Vector3(-3,5,16)],
	["court",10,Vector3(0,1,32),Vector3(0,6,8)],
]
const SAMPLES := 11

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("photo_profile requires a graphics device")
		quit(2)
		return
	var probe := OS.get_cmdline_user_args().has("--return-probe")
	if probe: seed(20261227)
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
	var route := VIEWS.duplicate()
	if probe:
		route = [VIEWS[0], ["brick",1,Vector3(-11,1.1,14),Vector3(-26,6,25)],
			["bench",0,Vector3(15.1,1.,7.1),Vector3(16.65,1.2,2.53)],
			VIEWS[1], VIEWS[0], VIEWS[1]]
	for view in route:
		var start_transfer := Time.get_ticks_usec()
		demo.transit.toggle()
		demo.transit.choose(view[1])
		if demo.transit.opened or demo.districts.district!=view[1]:
			push_error("Unreachable camera " + view[0])
			quit(1)
			return
		demo.player.set_physics_process(false)
		if view[0]=="cafe":
			demo.districts.chapter.lighting(true,false)
			demo.districts.chapter.set_rain(true,false)
		var home: Vector3 = demo.districts.point(view[1])
		demo.player.position = home+view[2]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+view[3])
		if probe:
			for frame in 12: await RenderingServer.frame_post_draw
			if view[0] in ["entry","copper"]:
				_probe(root.get_texture().get_image(),view[0])
			continue
		var setup_ms := (Time.get_ticks_usec()-start_transfer)/1000.
		for i in 6: await RenderingServer.frame_post_draw
		var pending := pipelines()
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
			" texture_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,.1),
			" setup_ms=",setup_ms," sampled_pipelines=",pipelines()-pending,
			" median_ms=",samples[SAMPLES>>1]," p95_ms=",samples[ceili(.95*SAMPLES)-1])
	quit(0)

func pipelines() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)

# Fixed 1218x562 QA crops. Report counts rather than saving player imagery.
func _probe(image: Image, label: String):
	assert(image.get_size()==Vector2i(1218,562))
	var box := Rect2i(225,305,112,58) if label=="entry" else Rect2i(0,277,500,73)
	var black := 0
	var highlights := 0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var c := image.get_pixel(x,y)
			if maxi(c.r8,maxi(c.g8,c.b8))<10: black += 1
			if mini(c.r8,mini(c.g8,c.b8))>170: highlights += 1
	print("RETURN ",label," black=",black," highlights=",highlights,
		" texture_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,.1))
