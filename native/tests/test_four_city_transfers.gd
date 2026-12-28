extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var weather = demo.get_node("Weather")
	weather.set_weather(2)
	var energy: float = demo.weather_sun.light_energy
	var far: float = demo.player.camera.far
	var fog: float = weather.environment.fog_density
	assert(city.travel(0))
	# Return before the queue_free sweep. Retired static bodies must already
	# be out of the physics space, even when a destination is revisited.
	var previous: WeakRef = weakref(city.tiles[city.center])
	assert(city.travel(8) and city.travel(0))
	var station_count := 0
	for body in city.get_children():
		if body.has_node("M10/Route"): station_count += 1
	print("Live M10 stations after same-frame return ",station_count)
	assert(station_count==1 and not previous.get_ref().is_inside_tree())
	await process_frame
	await process_frame
	assert(previous.get_ref()==null)
	var population := {}
	for i in [8,9,10,0,9,9,8,10,0]:
		demo.player.velocity = Vector3(0,-12,8)
		demo.player.camera.rotation.x = -.91
		demo.transit.toggle()
		demo.transit.choose(i)
		assert(not demo.transit.opened and city.district==i)
		assert(demo.player.velocity==Vector3.ZERO and demo.player.camera.rotation==Vector3.ZERO)
		assert(demo.get_node("Snowfall").visible==(i==0))
		for tick in 26: await physics_frame
		assert(demo.player.is_on_floor() and root.get_camera_3d()==demo.player.camera)
		assert(city.tiles.size()==25 and city.region(demo.player.position)==i)
		if i==0:
			assert(weather.mode==2 and is_equal_approx(demo.weather_sun.light_energy,energy))
			assert(is_equal_approx(weather.environment.fog_density,fog))
			assert(is_equal_approx(demo.player.camera.far,far))
		if population.has(i): assert(population[i]==city.get_child_count())
		population[i] = city.get_child_count()
	print("PASS: immediate and repeated four-city transfers, spawn, camera, weather and live tiles")
	quit()
