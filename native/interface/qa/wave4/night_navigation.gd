extends "res://tools/interface/journey.gd"
## The shipping entry scene owns every screen. Use an isolated XDG directory and OUT.
## --record: successive rendered frames, not a sequence of still screen captures.
var out:=OS.get_environment("OUT")
var rolling:=false
var sequence:=0
func frame():
	await process_frame
	if not out.is_empty():
		RenderingServer.force_draw(false)
		if rolling:
			var img:=root.get_texture().get_image()
			assert(img and img.save_jpg(out+"/frames/%04d.jpg"%sequence,.90)==OK)
			sequence+=1
func snap(id:String):
	await frame()
	if out.is_empty(): return
	assert(root.get_texture().get_image().save_jpg(out+"/"+id+".jpg",.94)==OK)
	print("FRAME ",id,"  ",root.size,"  ",current_scene.scene_file_path)
func click(id:String):
	assert(hub.buttons.has(id),str([hub.page,id]))
	var box:Rect2=hub.buttons[id].get_global_rect()
	touch(15,box.get_center(),true)
	await frame()
	touch(15,box.get_center(),false)
	await frame()
func run():
	assert(OS.get_cmdline_user_args().has("--disposable") and OS.get_cmdline_user_args().has("--interactive"))
	print("NIGHT_NAV ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name())
	await boot()
	await click("settings")
	await click("resume")
	assert(hub.page=="title" and hub.surface==null)
	await click("settings")
	await snap("01_general")
	for section in ["controls","picture","sound","world_ops"]:
		await click(section)
		assert(hub.surface.active==section)
		await snap("02_"+section)
	await click("controls")
	var desk=hub.surface
	var r:HSlider=desk.rails.camera_sense
	var old=r.value
	var at:=r.get_global_rect().get_center()
	touch(7,at,true)
	drag(7,at+Vector2(48,0),Vector2(48,0))
	touch(7,at+Vector2(48,0),false)
	assert(desk.draft.camera_sense!=old and O.values.camera_sense==old)
	await click("resume")
	assert(desk.confirm=="discard")
	await click("discard")
	assert(hub.page=="title" and O.values.camera_sense==old)
	await click("world")
	await snap("03_world")
	for i in 4:
		hub.preview.choose(hub,"CITY"+str(i))
		await snap("04_city"+str(i))
		assert(hub.preview.board.count>20)
	hub.leave_map()
	await frames(2)
	assert(hub.page=="title")
	await click("new")
	await click("confirm")
	await frames(9)
	game=current_scene
	pad=game.ui.touch
	hub=game.ui.hub
	assert(not hub.visible and game.ready_to_play)
	var prior:int=game.weather
	hub.open("settings")
	await click("picture")
	await click("atmosphere")
	await click("apply")
	assert(game.rain.visible==bool(O.values.atmosphere) and game.weather==prior)
	await click("atmosphere")
	await click("apply")
	await click("resume")
	await snap("05_walk")
	game.command(KEY_V)
	await frames(3)
	assert(game.flying)
	await snap("06_wings")
	game.command(KEY_V)
	hub.open("settings")
	await click("controls")
	await click("preview")
	await snap("07_hud_preview")
	await click("preview")
	await click("resume")
	assert(not hub.visible and not paused)
	pad.press(KEY_N)
	await frames(2)
	assert(hub.page=="phone")
	await snap("08_phone")
	for app in ["messages","spark","nav","radio","notes","echo","gallery"]:
		await click("app/"+app)
		await snap("09_"+app)
		assert(hub.surface.active==app)
	var phone=hub.surface
	var original:=root.get_camera_3d()
	var fov:=original.fov
	await click("lens")
	await click("zoom")
	assert(is_equal_approx(phone.lens.magnification(),1.5) and root.get_camera_3d().fov<fov and original.fov==fov)
	await click("framing")
	await click("step1")
	await snap("10_viewfinder")
	if out.is_empty():
		await click("back")
	else:
		await click("shoot")
		await frame()
		await frames(3)
		assert(phone.active=="gallery" and phone.album.files.size()>0)
		assert(phone.album.metadata(phone.album.files[0]).get("zoom")==1.5)
		await snap("11_album")
	assert(root.get_camera_3d()==original and original.fov==fov)
	hub.close()
	for code in [KEY_I,KEY_J]:
		pad.press(code)
		await frames(2)
		await click("app/clues" if code==KEY_I else "app/events")
		await snap("12_inventory" if code==KEY_I else "13_journal")
		hub.close()
	assert(not paused and pad.hands.is_empty())
	if not out.is_empty() and OS.get_cmdline_user_args().has("--record"):
		DirAccess.make_dir_recursive_absolute(out+"/frames")
		rolling=true
		pad.press(KEY_N)
		await frame()
		await click("app/nav")
		await click("world")
		for i in 50:
			hub.preview.board.yaw+=.009
			hub.queue_redraw()
			await frame()
		hub.preview.choose(hub,"CITY3")
		for i in 30:
			hub.preview.board.yaw+=.013
			hub.queue_redraw()
			await frame()
		hub.close()
		pad.press(KEY_N)
		await frame()
		await click("app/gallery")
		await click("lens")
		await click("framing")
		for i in 48:
			if i==23: await click("zoom")
			phone=hub.surface
			phone.lens.turn(Vector2(.92,.12))
			if i%4==0: phone.lens.shift(Vector3.FORWARD*.32)
			await frame()
		await click("back")
		rolling=false
		print("SEQUENCE ",sequence)
	print("NIGHT_NAV_PASS")
	quit()
