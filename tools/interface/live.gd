extends SceneTree
## Render the production host before opening the isolated viewport. One
## Telecentre point only. Intentionally no framebuffer readback.
func _initialize(): call_deferred("run")
func run():
	var demo=load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	assert(change_scene_to_node(demo)==OK)
	await scene_changed
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals=255
	assert(demo.districts.travel(5))
	var h=demo.get_node("TouchControls").overlay
	for warm in 4: await RenderingServer.frame_post_draw
	h.sync()
	var before:=Time.get_ticks_usec()
	print("LIVE_POINT ",demo.player.global_position," ",root.size)
	for step in 3: await RenderingServer.frame_post_draw
	print("LIVE_WORLD ",(Time.get_ticks_usec()-before)/3000.," ms")
	for lap in 2:
		var start:=Time.get_ticks_usec()
		var base:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		h.open("ATLAS")
		await RenderingServer.frame_post_draw
		var first:=Time.get_ticks_usec()
		for tick in 4:
			h.map_center.x+=1.
			h.queue_redraw()
			await RenderingServer.frame_post_draw
		var med:=(Time.get_ticks_usec()-first)/4000.
		var extra:=(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)-base)/1048576.
		print("LIVE_ATLAS ",[lap,(first-start)/1000.,med,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),extra])
		h.close()
		await RenderingServer.frame_post_draw
	print("LIVE_PASS")
	quit()
