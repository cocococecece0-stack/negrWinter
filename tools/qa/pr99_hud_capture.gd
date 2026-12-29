extends SceneTree
func _initialize(): call_deferred("run")
func frames(n:int=3):
	for i in n: await process_frame
func shot(n:String):
	for i in 4: await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.get_width()>1000)
	assert(frame.save_jpg(OS.get_environment("HUD_CAPTURE_DIR").path_join(n+".jpg"),.95)==OK)
	print("HUD_CAPTURE ",n," ",frame.get_size()," ",RenderingServer.get_current_rendering_method())
func tap(pos:Vector2):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index=4
		e.pressed=down
		e.position=pos
		root.push_input(e,true)
	await frames()
func run():
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames()
	var game = current_scene
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	if game.ui.menu!="": game.ui.toggle("")
	game.ui.paint()
	game.ui.touch.refresh()
	await shot("01-pacific-foot")
	game.hero.position=game.car.position+Vector3.RIGHT*2.2
	game.ui.touch.refresh()
	game.ui.touch.press(KEY_E)
	for i in 72: game.move(1./60.)
	assert(game.car.occupied)
	for i in 25: game.drive(1./60.,Vector3.FORWARD,false,false)
	game.ui.touch.refresh()
	game.ui.paint()
	await shot("02-driving")
	game.command(KEY_C)
	for i in 20: game.drive(1./60.,Vector3.FORWARD,false,false)
	game.ui.touch.refresh()
	game.ui.paint()
	await shot("03-cockpit")
	game.command(KEY_C)
	for i in 150: game.drive(1./60.,Vector3.ZERO,true,false)
	game.ui.touch.refresh()
	game.command(KEY_M)
	await frames()
	game.command(KEY_8)
	await frames(8)
	var demo = current_scene
	if not demo.has_node("TouchControls"):
		print("EXPEDITION NOT READY"); quit(3); return
	var player = demo.player
	var city = demo.districts
	var hud = demo.get_node("TouchControls").overlay
	if player.has_method("toggle_view"): player.toggle_view()
	hud.sync()
	await shot("04-morozov-field")
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.transit.toggle()
	demo.transit.choose(0)
	await frames(5)
	city.signals=255
	demo.world.progress["relays"]=255
	if city.travel(8):
		await frames(6)
		hud.sync()
		await shot("05-aurelia-field")
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3},true)
	if city.travel(9):
		city.stream(Vector3(12015,1,17))
		player.position=Vector3(12015,1,17)
		await frames(6)
		hud.sync()
		await shot("06-xinhai-field")
		var pad=demo.get_node("TouchControls")
		await tap(pad.ACTIONS.ATLAS*hud.size)
		await shot("07-local-map")
		if hud.sheet!="": await tap(hud.regions["CLOSE"].get_center())
		if player.has_method("toggle_view"): player.toggle_view()
	demo.world.progress["xinhai_grid"]=7
	if city.travel(10):
		await frames(6)
		hud.sync()
		await shot("08-noctis-field")
	quit()
