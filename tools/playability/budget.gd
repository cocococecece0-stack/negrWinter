extends SceneTree
## Run this external file on both builds. No capture or pixel readback.
var game
func _initialize(): call_deferred("run")
func bench(tag: String):
	for warm in 6: await RenderingServer.frame_post_draw
	var times := []
	var t := Time.get_ticks_usec()
	for tick in 10:
		await RenderingServer.frame_post_draw
		var next := Time.get_ticks_usec()
		times.append((next-t)/1000.)
		t=next
	times.sort()
	print("BENCH ",tag," ",root.size," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name(),
		" scene ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" total ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" verticesMetric ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		" MiB ",snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.01),
		" median/p95 ",(times[4]+times[5])*.5," ",times[-1])
func run():
	game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	if game.ui.menu!="": game.ui.toggle("")
	game.ui.paint()
	await bench("foot")
	game.ui.hide()
	await bench("unobstructed")
	game.ui.show()
	game.hero.position = game.car.position+Vector3.RIGHT*2.2
	game.ui.touch.refresh()
	game.ui.touch.press(KEY_E)
	for i in 70: game.move(1./60.)
	assert(game.car.occupied)
	game.ui.touch.refresh()
	await bench("drive")
	game.music.stop()
	game.free()
	for i in 4: await process_frame
	quit()
