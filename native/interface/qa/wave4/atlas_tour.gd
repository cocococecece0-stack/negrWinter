extends "res://tools/interface/journey.gd"
var out:=OS.get_environment("OUT")
func run():
	assert(OS.get_cmdline_user_args().has("--disposable"))
	root.disable_3d=true
	await boot()
	RenderingServer.force_draw(false)
	await press("world")
	for warmup in 3:
		await process_frame
		RenderingServer.force_draw(false)
	if not hub.preview or not hub.preview.board or hub.preview.board.count<=20:
		push_error("Player-entry atlas unavailable")
		quit(2)
		return
	print("MAP_OPEN: ",hub.preview.board.count)
	for i in 150:
		if i in [30,60,90,120]:
			var region:=int(i/30.)-1
			hub.preview.choose(hub,"CITY"+str(region))
			print("CITY ",region," board ",hub.preview.board.count)
		hub.preview.board.yaw+=.010
		if i%30==15: hub.preview.board.pitch+=4.
		hub.queue_redraw()
		await process_frame
		RenderingServer.force_draw(false)
		var image:=root.get_texture().get_image()
		assert(image and image.save_jpg(out+"/frames/%04d.jpg"%i,.90)==OK)
	print("ATLAS_TOUR_PASS ",root.size," 150 actual images; ",Engine.get_version_info().string)
	quit()
