extends SceneTree
## Contact is derived from road state, rain on glass from overhead clearance.
func _initialize(): call_deferred("_run")

func _run():
	assert(not FileAccess.file_exists("user://tide.cfg"))
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var car = game.car
	var spring = car.handling.suspension
	game.hero.position = car.position+Vector3.LEFT*2.35
	game.command(KEY_E)
	for i in 72: game.move(1./60.)
	assert(car.occupied)
	game.weather = 2
	game.atmosphere()
	for i in 70: game.drive(1./60.,Vector3.ZERO,true,false)
	assert(car.coach.film==1. and not spring.wake and car.coach.rain.playing)
	var canopy := AABB(Vector3(1.,3.,20.),Vector3(5.,.1,6.))
	game.city.solids.append([canopy,game])
	for i in 80: game.drive(1./30.,Vector3.ZERO,true,false)
	assert(car.coach.covered and car.coach.film==0. and not car.coach.rain.playing)
	assert(car.damp and absf(car.blades[0].rotation.z)<.002)
	game.city.solids.pop_back()
	var patch_count := 0
	for hz in [30,60]:
		for surface in [1,2,3,0]:
			car.park()
			car.position = Vector3(3.5,-.007,23.)
			car.occupied = true
			car.velocity = 13.
			car.surface = surface
			var expected: bool = surface in [1,2]
			for i in hz*2: car.step(1./hz,Vector3.FORWARD,false,true,surface==1)
			var wake = spring.wake
			assert(wake.visible==expected)
			if expected:
				assert(wake.multimesh.visible_instance_count==64)
				patch_count+=1
				if DisplayServer.get_name()!="headless":
					for j in 64:
						var at: Vector3 = wake.multimesh.get_instance_transform(j).origin
						assert(absf(at.y-spring.height(at)-.008)<.002)
						var payload: Color = wake.multimesh.get_instance_custom_data(j)
						assert(is_equal_approx(payload.g,float(surface==2)))
			wake._process(3.01)
			assert(not wake.visible and wake.multimesh.visible_instance_count==0)
	car.park()
	assert(not car.coach.rain.playing and patch_count==4)
	game.free()
	for i in 5: await process_frame
	OS.delay_msec(150)
	print("PASS cabin cover, water film, stopped rain voice, rear tyre ring and expiry on four surfaces at 30/60Hz")
	quit()
