extends SceneTree
## Run this same script in a fresh process at each revision. No image readback.
func _initialize():
	call_deferred("_run")

func _run():
	assert(DisplayServer.get_name()!="headless")
	var scene = load("res://native/morozov_destructible_demo.tscn").instantiate()
	scene.sandbox_run = true
	root.add_child(scene)
	scene.mission._set_stage(3)
	scene.mission._process(.016)
	scene.districts.signals = 255
	scene.player.viewmodel.hide()
	scene.get_node("TouchControls").hide()
	scene.get_node("MissionHUD").hide()
	var camera: Camera3D = scene.player.camera
	print("CONFIG ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",root.scaling_3d_scale," ",root.msaa_3d)
	for id in range(8):
		assert(scene.districts.travel(id))
		scene.player.set_physics_process(false)
		var centre: Vector3 = scene.districts.point(id)
		scene.get_node("Weather").set_weather([0,1,0,0,0,1,2,1][id])
		var eye := Vector3(-1.6,1.67,43.)
		var target := Vector3(-4.,3.,13.)
		if id==0:
			eye = Vector3(.7,1.67,15.)
			target = Vector3(.1,2.4,-6.)
		if id==3:
			eye = Vector3(13.,1.67,-15.)
			target = Vector3(25.,2.4,-24.)
		scene.player.rotation = Vector3.ZERO
		scene.player.position = centre+eye-camera.position
		scene.districts.stream(scene.player.position)
		camera.fov = 55.
		camera.look_at(centre+target)
		for frame in 9: await RenderingServer.frame_post_draw
		var draws := []
		var primitives := []
		var memory := []
		for frame in 5:
			await RenderingServer.frame_post_draw
			draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
			primitives.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			memory.append(snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1))
		draws.sort()
		primitives.sort()
		memory.sort()
		print("SAMPLE ",id," ",draws[2]," ",primitives[2]," ",memory[2])
	scene.free()
	print("COUNTERS PASS")
	quit()
