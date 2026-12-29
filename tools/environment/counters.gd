extends SceneTree
## Run the same external script against both revisions. No capture or pixel readback.
const XH = preload("res://tools/xinhai_v4/counters.gd")

var demo

func _initialize():
	call_deferred("_run")

func _view(label: String, eye: Vector3, target: Vector3, fov: float):
	demo.player.set_physics_process(false)
	var camera: Camera3D = demo.player.camera
	demo.player.rotation = Vector3.ZERO
	demo.player.position = eye-camera.position
	demo.districts.stream(demo.player.position)
	camera.fov = fov
	camera.look_at(target)
	var draws := []
	var prim := []
	var memory := []
	for frame in 5:
		await RenderingServer.frame_post_draw
		if frame<2: continue
		draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		prim.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		memory.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	draws.sort()
	prim.sort()
	memory.sort()
	assert(draws[1]>0 and prim[1]>0)
	print("SAMPLE ",label," ",draws[1]," ",prim[1]," ",memory[1])

func _run():
	assert(RenderingServer.get_current_rendering_method() in ["mobile","forward_plus"] and DisplayServer.get_name()!="headless")
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	print("CONFIG ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name()," ",root.size," ",root.scaling_3d_scale," ",root.msaa_3d)
	assert(city.travel(0))
	demo.get_node("Weather").set_weather(2)
	await _view("north",Vector3(.7,1.67,15.),Vector3(.1,2.4,-6.),55.)
	assert(city.travel(8))
	city.chapter.set_rain(true,false)
	await _view("coast",Vector3(8001,1.6,35),Vector3(8004,1.4,19),66.)
	assert(city.travel(9))
	city.line.sky.select(3)
	var view = XH.VIEWS[2]
	await _view(view[0],XH.HUB+view[1],XH.HUB+view[2],72.)
	assert(city.travel(10))
	demo.get_node("Climate").noctis_mode = 1
	await _view("court",Vector3(16001,1.55,69),Vector3(16007,3,82),69.)
	demo.free()
	OS.delay_msec(125)
	for frame in 3: await process_frame
	print("ENVIRONMENT_COUNTERS_PASS")
	quit()
