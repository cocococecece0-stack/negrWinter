extends SceneTree
## Editor QA only. One live scene per process to bound llvmpipe compilation memory.
func _initialize():
	if not OS.has_feature("editor") or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-") or OS.get_environment("W4_SHOTS").is_empty():
		quit(2)
		return
	call_deferred("run")

func take(tag:String):
	await RenderingServer.frame_post_draw
	var file:=OS.get_environment("W4_SHOTS").path_join(tag+".png")
	var frame:=root.get_texture().get_image()
	assert(frame.save_png(file)==OK)
	var eye=root.get_camera_3d()
	print("SHOT ",tag," ",FileAccess.get_sha256(file)," ",eye.global_position if eye else Vector3.ZERO,
		" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" gpu=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

func run():
	seed(223707)
	var name:=OS.get_environment("W4_FRAME")
	assert(name in ["shell","seam","0","8","9","10"])
	if name=="shell":
		assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
		await scene_changed
		await take("shell")
		while not current_scene or not current_scene.has_node("CutsceneDirector"): await process_frame
		await take("entry")
	elif name=="seam":
		assert(change_scene_to_file("res://native/main.tscn")==OK)
		await scene_changed
		var game=current_scene
		assert(not game.music.stream and not game.retreat.sound.stream)
		for i in 7: await process_frame
		var film=game.get_node("CutsceneDirector")
		var at:=Node3D.new()
		game.add_child(at)
		at.global_position=game.hero.global_position+Vector3.UP*1.38
		assert(film.present("first_rewind",at,"preview",film.generation))
		await take("seam-start")
		for i in 51: await process_frame
		await take("seam-end")
		await process_frame
		film.stop("skip")
		assert(game.cam.current and game.is_physics_processing())
	else:
		assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
		await scene_changed
		var game=current_scene
		game.districts.signals=255
		game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send",
			"xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
		assert(game.districts.travel(int(name)))
		for i in 3: await process_frame
		await take("region_"+name)
	await process_frame
	unload_current_scene()
	OS.delay_msec(150)
	await process_frame
	quit()
