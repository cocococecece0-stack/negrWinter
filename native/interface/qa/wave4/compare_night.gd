extends "res://tools/interface/journey.gd"
var out:=OS.get_environment("OUT")
func capture(id:String):
	for i in 2:
		await process_frame
		RenderingServer.force_draw(false)
	var img:=root.get_texture().get_image()
	assert(img and img.save_jpg(out+"/"+id+".jpg",.94)==OK)
	print("COMPARISON ",id)
func run():
	assert(OS.get_cmdline_user_args().has("--disposable"))
	await boot()
	# Same session seed, resolution, resource cache, input and framing on both branches.
	hub.go("world")
	await capture("atlas")
	hub.leave_map()
	hub.go("settings")
	hub.surface.choose("picture")
	await capture("graphics")
	hub.surface.choose("controls")
	hub.surface.choose("preview")
	await capture("hud-layout")
	hub.go("title")
	await frames(3)
	hub.choose("new")
	await frames(3)
	hub.choose("confirm")
	RenderingServer.force_draw(false)
	await frames(12)
	game=current_scene
	hub=game.ui.hub
	pad=game.ui.touch
	assert(game.ready_to_play and not paused and not hub.visible)
	pad.press(KEY_N)
	await frames(2)
	assert(hub.page=="phone")
	await capture("phone")
	print("COMPARE_PASS")
	quit()
