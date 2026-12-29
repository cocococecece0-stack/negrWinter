extends SceneTree
const Route = preload("res://native/transport/boulevard.gd")
func _initialize(): call_deferred("_run")

func button(touch, key: int) -> Vector2:
	for b in touch.buttons:
		if b[1]==key: return b[0].get_center()
	assert(false)
	return Vector2.ZERO

func _run():
	var game = load("res://native/main.tscn").instantiate()
	game.args.append("--mesh-inventory")
	root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var car = game.car
	var pad = game.ui.touch
	game.hero.position = car.position+Vector3.RIGHT*2.2
	pad.refresh()
	pad.press(KEY_E)
	for tick in 60: game.move(1./60.)
	pad.refresh()
	var stick: Vector2 = pad.center+Vector2(54,-60)
	var brake := button(pad,KEY_SPACE)
	pad.simulate(1,stick,true)
	car.velocity = 5.
	pad.simulate(2,brake,true)
	pad.press(KEY_C)
	game.move(1./30.)
	assert(car.cockpit and pad.held(-2) and pad.held(KEY_SPACE))
	assert(car.steering<0. and car.velocity<5. and car.tail_material.emission_energy_multiplier>2.)
	pad.press(KEY_E)
	assert(car.occupied)
	pad.simulate(1,stick,false)
	pad.simulate(2,brake,false)
	var traffic = car.convoy
	for i in 720:
		var frame := Route.sample(i*Route.LOOP/720.)
		for x in [-1.4,1.4]:
			for z in [-2.5,2.5]:
				var point := frame*Vector3(x,0,z)
				assert(absf(point.x)<5.8 and point.z> -50. and point.z<170.)
	for hz: int in [30,60]:
		car.park()
		car.occupied = true
		car.position = Vector3(3.42,.03,23.)
		car.heading = 0.
		car.velocity = 24.
		traffic.along[0] = 139.
		traffic.frames[0] = Route.sample(139.)
		var closest := INF
		traffic.speed[0] = 0.
		for step in hz*2:
			traffic.advance(1./hz,car,car.position,false)
			car.step(1./hz,Vector3.FORWARD,false,true)
			closest = minf(closest,car.position.z-traffic.frames[0].origin.z)
			assert(car.position.z-traffic.frames[0].origin.z>4.74)
		print("Nearest centre separation ",hz," Hz ",closest)
		assert(closest<4.77)
	print("PASS three simultaneous touches, exit lock, kerb envelope, GT vs moving van 30/60 Hz")
	game.music.stop()
	game.queue_free()
	for j in 3: await process_frame
	quit()
