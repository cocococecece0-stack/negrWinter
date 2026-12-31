extends SceneTree
## Isolated main entry through M / 8. The campaign departure writes tide.cfg.
func _initialize(): call_deferred("_run")

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists("user://tide.cfg"):
		quit(2)
		return
	root.disable_3d = true
	change_scene_to_file("res://native/main.tscn")
	await process_frame
	await process_frame
	var game = current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var car = game.car
	for i in 2:
		game.hero.position = car.to_global(Vector3(0,0,3.86))
		game.command(KEY_E)
	assert(car.spec.key=="courier")
	game.hero.position = car.to_global(Vector3(-2.35,0.,car.spec.seat.z-.064))
	game.command(KEY_E)
	for i in 40: game.move(1./30.)
	assert(car.occupied)
	if not car.cockpit: game.command(KEY_C)
	game.weather = 2
	for i in 75: game.drive(1./60.,Vector3.FORWARD,false,true)
	var at: Vector3 = car.position
	assert(car.velocity>3. and car.handling.suspension.wake.visible)
	var old := [car,car.coach,car.coach.driver,car.handling.suspension.wake,car.convoy]
	if game.mobile:
		game.ui.touch.refresh()
		game.ui.touch.press(KEY_M)
		assert(game.ui.menu=="map")
		game.ui.touch.refresh()
		game.ui.touch.press(KEY_8)
	else:
		game.command(KEY_M)
		game.command(KEY_8)
	assert(game.entering_morozov)
	await process_frame
	await process_frame
	await process_frame
	for node in old: assert(not is_instance_valid(node))
	var demo = current_scene
	assert(demo.scene_file_path.ends_with("morozov_destructible_demo.tscn"))
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var counts := []
	for lap in 3:
		for zone in [8,9,10,1]:
			assert(city.travel(zone))
			if zone==10: city.night_city.visit(1)
			print("VISIT ",lap," ",zone)
			for i in 5: await physics_frame
			assert(demo.player.is_physics_processing() and not city.journey.cabin)
			assert(not city.journey.departures().is_empty() and not city.journey.controls_time())
			assert(not demo.world.progress.has("passenger_v4"))
		var fleet = city.bus.fleet
		counts.append(fleet.find_children("*","AnimatableBody3D",true,false).size())
	assert(counts.max()==counts.min())
	change_scene_to_file("res://native/main.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.music.stop()
	car = game.car
	assert(car.occupied and car.cockpit and car.spec.key=="courier" and car.velocity==0.)
	var motion=game.get_node("MotionV2")
	motion._physics_process(1./30.)
	assert(car.position.distance_to(at)<.003 and motion.body.actor.is_visible_in_tree())
	assert(motion.driver.model==car.spec.key and motion.body.last_mode==2 and not car.coach.driver)
	game.ui.toggle("")
	game.command(KEY_E)
	for i in 36: game.move(1./30.)
	assert(game.hero.visible and not car.occupied)
	print("PASS main, moving Courier, M/8, unload, 12 transfers, fleet bodies ",counts," tide.cfg restart and exit")
	game.queue_free()
	for i in 8: await process_frame
	OS.delay_msec(160)
	quit()
