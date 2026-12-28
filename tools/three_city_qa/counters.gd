extends SceneTree
## Run the same external script against both revisions. No capture or pixel readback.
const XH = preload("res://tools/xinhai_v4/counters.gd")
const NO = preload("res://tools/noctis_profile.gd")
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
	for frame in 8:
		await RenderingServer.frame_post_draw
		if frame<5: continue
		draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		prim.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		memory.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	draws.sort()
	prim.sort()
	memory.sort()
	assert(draws[1]>0 and prim[1]>0)
	print("SAMPLE ",label," ",draws[1]," ",prim[1]," ",memory[1])

func _run():
	assert(RenderingServer.get_current_rendering_method()=="mobile" and DisplayServer.get_name()!="headless")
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
	for id in 8:
		assert(city.travel(id))
		var origin: Vector3 = city.point(id)
		demo.get_node("Weather").set_weather([0,1,0,0,0,1,2,1][id])
		var eye := Vector3(-1.6,1.67,43.)
		var target := Vector3(-4.,3.,13.)
		if id==0:
			eye = Vector3(.7,1.67,15.)
			target = Vector3(.1,2.4,-6.)
		if id==3:
			eye = Vector3(13.,1.67,-15.)
			target = Vector3(25.,2.4,-24.)
		await _view("M"+str(id),origin+eye,origin+target,55.)
	assert(city.travel(9))
	for view in XH.VIEWS:
		if view[0] not in ["east_dock","drain","crossing","pavers","junction","timber","rails","lotus"]: continue
		var sky = city.line.sky
		sky.select(view[3])
		if view[3]==3:
			sky.rain.use_fixed_seed = true
			sky.rain.seed = 93415
			sky.rain.preprocess = sky.rain.lifetime
			sky.rain.restart(true)
		await _view("X_"+view[0],XH.HUB+view[1],XH.HUB+view[2],72.)
	assert(city.travel(10))
	var night = city.night_city
	for view in NO.VIEWS:
		night.visit(view[1])
		await _view("N_"+view[0],night.HUB+view[2]+Vector3.UP*.65,night.HUB+view[3],72.)
	demo.free()
	print("THREE_CITY_COUNTERS_PASS")
	quit()
