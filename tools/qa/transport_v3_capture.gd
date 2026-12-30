extends SceneTree
## Exact source capture, no material/mesh alterations; scripted setup and driving.
func _initialize(): call_deferred("run")

func settle(n: int = 5):
	for i in n: await RenderingServer.frame_post_draw

func shot(name: String):
	await settle(3)
	var img := root.get_texture().get_image()
	assert(img.save_jpg(OS.get_environment("QA_DIR").path_join(name+".jpg"),.96)==OK)
	print("CAPTURE ",name," ",img.get_size())

func run():
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.ui.visible = false
	game.music.stop()
	var car = game.car
	print("SOURCE_RENDER ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name())
	for id in [4,5,6,7]:
		var model: Dictionary = car.Catalog.Fleet[id]
		assert(car.restore({"p":Vector3(3.5,-.007,23.),"yaw":0.,"aboard":true,"view":true,"model":model.key}))
		game.day = true
		game.weather = 1
		game.atmosphere()
		car.cockpit = false
		game.camera_ready = false
		for i in 8: game.drive(1./60.,Vector3.ZERO,true,false)
		# Real vehicle mesh on the game street, with camera on the front quarter.
		game.cam.position = car.to_global(Vector3(4.7,2.25,-4.7))
		game.cam.look_at(car.global_position+Vector3.UP*.85)
		await shot(model.key+"-outside")
		car.cockpit = true
		game.weather = 0
		game.day = false
		game.atmosphere()
		for i in 65: game.drive(1./60.,Vector3.ZERO,true,false)
		await shot(model.key+"-cockpit")
	# Actual moving car, real gameplay drive and camera; 12 fps fixed capture.
	assert(car.restore({"p":Vector3(3.5,-.007,23.),"yaw":0.,"aboard":true,"view":true,"model":"vector"}))
	game.day = true
	game.weather = 0
	game.atmosphere()
	car.cockpit = true
	game.camera_ready = false
	var dir := OS.get_environment("QA_DIR").path_join("frames")
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	var start: Vector3 = car.position
	for f in 48:
		for tick in 5: game.drive(1./60.,Vector3(0.,0.,-1.),false,false)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		assert(img.save_jpg(dir.path_join("%04d.jpg"%f),.92)==OK)
	print("MOTION ",start," -> ",car.position," metres ",car.position.distance_to(start))
	assert(car.position.distance_to(start)>2.)
	game.queue_free()
	await process_frame
	quit()
