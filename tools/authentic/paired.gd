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
	var cost := []
	for frame in 12:
		var start := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if frame<5: continue
		cost.append((Time.get_ticks_usec()-start)*.001)
		draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		prim.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		memory.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	draws.sort()
	prim.sort()
	memory.sort()
	cost.sort()
	assert(draws[1]>0 and prim[1]>0)
	print("SAMPLE ",label," ",draws[3]," ",prim[3]," ",snapped(memory[3]/1048576.,.1)," ",snapped(cost[3],.1)," ",snapped(cost[-1],.1))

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
	for id in [0,8,9,10]:
		if OS.has_environment("ROOM_CITY") and int(OS.get_environment("ROOM_CITY"))!=id: continue
		assert(city.travel(id))
		var anchor: Vector3
		var front: Vector3
		var outside: Vector3
		match id:
			0:
				anchor = Vector3(-11.68,.025,-2.9)
				front = Vector3.LEFT
				outside = Vector3(-15,0,1.04)
			8:
				city.chapter.visit(0)
				var venue = city.chapter.nearby_venue()
				anchor = venue.global_position+Vector3(0,-.07,venue.back-.7)
				front = Vector3.FORWARD
				outside = venue.global_position+Vector3(0,0,venue.front-4)
			9:
				anchor = Vector3(11928.4,-.09,-43.75)
				front = Vector3.BACK
				outside = Vector3(11926,0,-21)
			10:
				city.night_city.visit(0)
				anchor = Vector3(16003.9,-.1,81.15)
				front = Vector3.BACK
				outside = Vector3(16000,0,75)
		await _view(str(id)+"_street",outside+Vector3.UP*1.55,anchor+Vector3.UP*1.2,72.)
		if id==0: demo.interiors.interact("morozov/north/demo/flat01/door")
		await _view(str(id)+"_inside",anchor+Vector3.UP*1.55+front*2.72,anchor+Vector3.UP,72.)
	demo.free()
	await create_timer(.15).timeout
	print("INTERIOR_COUNTERS_PASS")
	quit()
