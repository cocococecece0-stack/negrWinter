extends SceneTree
func _initialize(): call_deferred("_run")
func shot(name: String):
	for i in 10: await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.get_width()==1440 and frame.get_height()==810)
	assert(frame.save_jpg(OS.get_environment("GT_CAPTURE_DIR").path_join(name+".jpg"),.96)==OK)
	print("GT_CAPTURE ",name," ",frame.get_size()," ",RenderingServer.get_current_rendering_method())
func _run():
	var game = load("res://native/main.tscn").instantiate()
	game.args.append("--mesh-inventory")
	root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var car = game.car
	game.hero.position = car.position+Vector3.LEFT*2.35
	game.command(KEY_E)
	for i in 22: game.move(1./60.)
	assert(car.swinging and car.occupied)
	var p: Vector3 = car.to_global(Vector3(-3.2,1.9,-4.4))
	game.cam.position = p
	game.cam.look_at(car.to_global(Vector3(0,.8,0)))
	await shot("01-boarding")
	for i in 42: game.move(1./60.)
	assert(car.occupied and not car.swinging)
	game.cam.position = car.to_global(Vector3(3.5,2.1,4.5))
	game.cam.look_at(car.to_global(Vector3(0,.72,0)))
	await shot("02-rear")
	game.cam.position = car.to_global(Vector3(-3.7,2.0,-4.3))
	game.cam.look_at(car.to_global(Vector3(0,.68,0)))
	await shot("03-front")
	game.command(KEY_C)
	assert(car.cockpit)
	for i in 20: game.drive(1./60.,Vector3.FORWARD,false,false)
	await shot("04-cockpit")
	game.queue_free()
	for i in 4: await process_frame
	quit()

