extends SceneTree
func _initialize(): call_deferred("_test")

func _test():
	var game = load("res://native/main.tscn").instantiate()
	game.args.append("--mesh-inventory") # Skip soundtrack playback in the headless input test.
	root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.ui.toggle("")
	var car = game.car
	var pad = game.ui.touch
	game.hero.position = car.position+Vector3.RIGHT*2.2
	pad.refresh()
	pad.press(KEY_E)
	for tick in 60: game.move(1./60.)
	assert(car.occupied)
	pad.refresh()
	pad.simulate(1,pad.center-Vector2(0,87),true)
	pad.press(KEY_C)
	assert(car.cockpit and pad.held(-2))
	game.move(.05)
	assert(car.velocity>0. and game.cam.position.distance_to(car.position)<1.5)
	pad.simulate(1,Vector2.ZERO,false)
	game.drive(.06,Vector3(.6,0,-.6),false,false)
	assert(car.steering<0. and absf(car.wheels[0].basis.x.z)>.01)
	assert(is_zero_approx(car.wheels[1].basis.x.z))
	car.velocity = 7.
	game.command(KEY_E)
	assert(car.occupied)
	car.step(.1,Vector3.ZERO,true,false,false)
	var dry: float = car.velocity
	car.velocity = 7.
	car.step(.1,Vector3.ZERO,true,false,true)
	assert(car.velocity>dry and car.blades[0].rotation.z<0.)
	pad.press(KEY_C)
	game.drive(.05,Vector3.ZERO,true,false)
	assert(not car.cockpit and game.cam.position.distance_to(car.position)>2.)
	var behind: Vector3 = car.global_basis.z
	var obstacle: Vector3 = car.position+behind*3.3
	game.city.solids.append([AABB(obstacle-Vector3(.35,0,.35),Vector3(.7,4.,.7)),game])
	game.drive(.005,Vector3.ZERO,true,false)
	assert((game.cam.position-car.position).dot(behind)<3.1)
	game.city.solids.pop_back()
	for i in 12: game.drive(.1,Vector3.ZERO,true,false)
	game.command(KEY_E)
	for tick in 60: game.move(1./60.)
	assert(not car.occupied and game.hero.visible)
	assert(is_zero_approx(car.sweep) and is_zero_approx(car.blades[0].rotation.z))
	print("PASS: GT entry, independent camera tap, cockpit, steering, wet stop, wipers, chase, moving lock and exit")
	game.music.stop()
	game.queue_free()
	for i in 4: await process_frame
	quit()
