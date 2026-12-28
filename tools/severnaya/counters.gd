extends SceneTree
## Run this identical script against the two checkouts. No framebuffer access.
func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.player.set_physics_process(false)
	print("DEVICE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method(),
		" ",root.size," scale=",root.scaling_3d_scale," msaa=",root.msaa_3d)
	for sample in [
		["street",0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6)]]:
		demo.get_node("Weather").set_weather(sample[1])
		demo.player.position = sample[2]
		demo.player.rotation = Vector3.ZERO
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(sample[3])
		for i in 2: await RenderingServer.frame_post_draw
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		print(sample[0]," draws=",root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadows=",root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" video_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" texture_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,.1))
	quit()
