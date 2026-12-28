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
	for id in [0,2,3]:
		assert(city.travel(id))
		var at: Vector3 = city.point(id)+city.STOPS[id]
		await _view("M"+str(id),at+Vector3(1,1.55,7),at+Vector3(0,1.32,-2),66.)
	assert(city.travel(9))
	city.line.sky.select(2)
	for pair in [
		["Gallery",Vector3(-26,5,20),Vector3(-31,4.1,21)],
		["Tea",Vector3(-17,1.5,-300),Vector3(-20,2,-294)],
		["Yard",Vector3(-18,1.6,299),Vector3(-18,1,294)]]:
		await _view(pair[0],XH.HUB+pair[1],XH.HUB+pair[2],68.)
	assert(city.travel(10))
	var night = city.night_city
	for i in 3:
		night.visit(i)
		var origin: Vector3 = night.HUB+Vector3.RIGHT*100*i
		await _view("N"+str(i),origin+Vector3(1.,1.53,86.6),origin+Vector3(.1,1.32,90),72.)
	demo.free()
	print("STREETSIDE_PASS")
	quit()
