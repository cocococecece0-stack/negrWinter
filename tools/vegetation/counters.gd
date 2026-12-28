extends SceneTree
## Run the same external script against both revisions. No capture or pixel readback.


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
	for frame in 4:
		await RenderingServer.frame_post_draw
		if frame<1: continue
		draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		prim.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		memory.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	draws.sort()
	prim.sort()
	memory.sort()
	assert(draws[1]>0 and prim[1]>0)
	print("SAMPLE ",label," ",draws[1]," ",prim[1]," ",memory[1]," ",
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))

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
	if OS.get_cmdline_user_args().has("--east"):
		assert(city.travel(9))
		city.line.sky.select(2)
		await _view("Bamboo",Vector3(11983,1.5,-300),Vector3(11980,2,-294),68.)
		assert(city.travel(10))
		var court: Vector3 = city.night_city.HUB
		await _view("Court",court+Vector3(1,1.53,73),court+Vector3(5,.9,80),72.)
	else:
		assert(city.travel(0))
		await _view("Fir", Vector3(4,1.55,8),Vector3(10,2,1),70.)
		assert(city.travel(8))
		var plaza: Vector3 = city.point(8)
		await _view("Plane",plaza+Vector3(4,1.55,26),plaza+Vector3(11,3,36),70.)
	demo.free()
	print("VEGETATION_PASS")
	quit()
