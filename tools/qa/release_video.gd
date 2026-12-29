extends SceneTree
var counter:=0
func _initialize(): call_deferred("run")
func frames(n:int=3):
	for i in n: await process_frame
func record(game):
	game.ui.touch.refresh()
	game.ui.paint()
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_jpg(OS.get_environment("FRAMES").path_join("%05d.jpg"%counter),.9)==OK)
	counter+=1
func run():
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames()
	var game=current_scene
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	if game.ui.menu!="": game.ui.toggle("")
	var car=game.car
	var model:Dictionary=car.Catalog.Fleet[0]
	game.hero.position=car.position+Vector3(-2.35,0,model.seat.z-.064)
	game.ui.touch.refresh()
	game.command(KEY_E)
	for frame in 75: game.move(1./60.)
	assert(car.occupied and not car.swinging)
	if car.cockpit: game.command(KEY_C)
	for i in 90:
		for f in 4: game.drive(1./60.,Vector3.FORWARD,false,false)
		await record(game)
	if not car.cockpit: game.command(KEY_C)
	for i in 90:
		for f in 4: game.drive(1./60.,Vector3.FORWARD,false,false)
		await record(game)
	print("RECORDED ",counter)
	quit()
