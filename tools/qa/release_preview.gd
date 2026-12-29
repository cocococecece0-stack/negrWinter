extends SceneTree
func _initialize(): call_deferred("run")
func frames(n:int=3):
	for i in n: await process_frame
func shot(name:String):
	for i in 6: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_jpg(OS.get_environment("QA_DIR").path_join(name+".jpg"),.96)==OK)
	print("FLEET_CAPTURE ",name," ",img.get_size())
func run():
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames()
	var game=current_scene
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	if game.ui.menu!="": game.ui.toggle("")
	var car=game.car
	for i in [0,1,2,3]:
		var model: Dictionary=car.Catalog.Fleet[i]
		if i!=0:
			game.hero.position=car.position+car.basis.z*3.78
			game.ui.touch.refresh()
			game.command(KEY_E)
			assert(car.spec==model and not car.occupied)
		game.hero.position=car.position+Vector3(-2.35,0,model.seat.z-.064)
		game.ui.touch.refresh()
		game.command(KEY_E)
		for frame in 75: game.move(1./60.)
		assert(car.occupied and not car.swinging)
		if car.cockpit: game.command(KEY_C)
		for frame in 20: game.drive(1./60.,Vector3.ZERO,false,false)
		game.ui.touch.refresh()
		game.ui.paint()
		await shot(model.key+"-exterior")
		if not car.cockpit: game.command(KEY_C)
		for frame in 20: game.drive(1./60.,Vector3.ZERO,false,false)
		game.ui.touch.refresh()
		game.ui.paint()
		await shot(model.key+"-cabin")
		game.command(KEY_E)
		for frame in 75: game.move(1./60.)
		assert(not car.occupied)
		await frames()
	print("FLEET_FOUR_PASS")
	quit()
