extends "res://tools/interface/journey.gd"
## Offline QA only. Read the active game viewport after a real submitted frame.
var args:=OS.get_cmdline_user_args()
var out:=OS.get_environment("OUT")
var old:=false
var timeline:=[]
func grab(id:String):
	await frames(3)
	for j in 2:
		RenderingServer.force_draw(false)
		await process_frame
	var snap:=root.get_texture().get_image()
	assert(snap and snap.save_png(out+"/"+id+".png")==OK)
	var eye:=root.get_camera_3d()
	var row:=[id,root.size,eye.global_position if eye else null,RenderingServer.get_current_rendering_method(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	print("GRAB ",row)
	timeline.append(row)
func run():
	assert(args.has("--interactive") and args.has("--disposable") and not out.is_empty() and DisplayServer.get_name()!="headless")
	old=args.has("--before")
	print("CAPTURE ",args[-1]," ",RenderingServer.get_video_adapter_name())
	root.disable_3d=true
	await boot()
	hub.go("world")
	await grab("01_atlas")
	if args.has("--tour"):
		for i in 4:
			hub.preview.choose(hub,"CITY"+str(i))
			await grab("region%d"%i)
		hub.preview.choose(hub,"FIT")
		await frames()
		var board=hub.preview.board
		var target:float=board.yaw
		for i in 36:
			board.yaw=target+.35*sin(float(i)*TAU/36.)
			hub.queue_redraw()
			await frames(2)
			RenderingServer.force_draw(false)
			await process_frame
			var snap:=root.get_texture().get_image()
			assert(snap.save_png(out+"/turn%02d.png"%i)==OK)
		print("ROLL_PASS 36 frames")
	hub.go("title")
	await frames(2)
	await grab("00_title")
	hub.choose("settings")
	await frames(2)
	if old:
		hub.choose("controls")
		await grab("02_controls")
		hub.go("picture")
		await grab("03_graphics")
	else:
		var desk=hub.surface
		desk.choose("controls")
		await grab("02_controls")
		desk.choose("picture")
		await grab("03_graphics")
		desk.choose("controls")
		desk.choose("preview")
		await grab("04_layout")
	hub.go("title")
	await frames(2)
	if args.has("--play"):
		hub.choose("new")
		await frames(2)
		hub.choose("confirm")
		RenderingServer.force_draw(false)
		await frames(12)
		game=current_scene
		hub=game.ui.hub
		pad=game.ui.touch
		assert(game.ready_to_play and not paused and not hub.visible)
		root.disable_3d=false
		await grab("05_hud")
		game.command(KEY_V)
		await frames(49)
		await grab("06_wings")
		game.command(KEY_V)
		await frames(40)
		if not old:
			hub.open("settings")
			hub.surface.choose("controls")
			hub.surface.choose("preview")
			await grab("07_preview")
			hub.close()
			if args.has("--apps"):
				pad.press(KEY_N)
				assert(hub.visible and paused)
				await grab("08_phone")
				for key in ["messages","spark","gallery","nav","radio","notes","echo"]:
					await press("app/"+key)
					await grab("app_"+key)
				await press("app/gallery")
				await press("lens")
				await press("step1")
				await grab("lens")
				await press("shoot")
				RenderingServer.force_draw(false)
				await frames(3)
				assert(hub.surface.album.files.size()==1)
				assert(not hub.surface.album.metadata(hub.surface.album.files[0]).evidence)
				await grab("album")
				hub.close()
				pad.press(KEY_I)
				await press("app/clues")
				await grab("letter")
				hub.close()
				pad.press(KEY_J)
				await press("app/events")
				await grab("events")
				hub.close()
				assert(not paused and pad.hands.is_empty())
				game.command(KEY_P)
				await frames(6)
				await grab("weather")
				game.hero.position=game.car.position+Vector3.RIGHT*2.2
				pad.refresh()
				pad.press(KEY_E)
				await frames(80)
				assert(game.car.occupied)
				pad.press(KEY_C)
				await frames(12)
				await grab("cockpit")
				pad.press(KEY_N)
				await press("app/nav")
				await grab("car_nav")
				hub.close()
	get_tree_cleanup()
	await frames(9)
	print("CAPTURE_PASS ",timeline.size())
	quit()
func get_tree_cleanup():
	paused=false
	game.queue_free()
