extends SceneTree
## Actual city slabs and body sweep. Only the approach to the raised
## shoulder adds a test strip. Do not drive the AI in this matched run.
func _initialize(): call_deferred("_run")

func _run():
	assert(not FileAccess.file_exists("user://tide.cfg"))
	root.disable_3d = true
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var car = game.car
	var times := []
	var peak_error := 0.
	for spec in car.Catalog.Fleet:
		for road in 4:
			var sample := Vector3.ZERO
			for hz: int in [30,60]:
				var dt := 1./hz
				for lane in 2:
					var bus = car.convoy
					bus.along[lane] = [75.,205.][lane]
					bus.speed[lane] = 0.
					bus.frames[lane] = bus.sample(bus.along[lane])
				game.weather = 0 if road==1 else 1
				assert(car.restore({"p":Vector3(3.5,-.007,23.),"yaw":0.,"aboard":true,"view":true,"model":spec.key}))
				assert(car.spec.key==spec.key)
				# Rain must come from main.drive, not a test-only grip override.
				car.surface = 0 if road==1 else road
				var peak := 0.
				var metres := 0.
				var at_brake := 0.
				var heading := 0.
				for i in hz*7:
					var t := i*dt
					var steer := .33 if t<.5 else (-.33 if t<1. else 0.)
					var command := Vector3(steer,0,-1.)
					var start: Vector3 = car.position
					var begin := Time.get_ticks_usec()
					game.drive(dt,command,t>=2.,true)
					times.append(Time.get_ticks_usec()-begin)
					metres += car.position.distance_to(start)
					if t<2.: at_brake = metres
					peak = maxf(peak,car.velocity)
					heading = maxf(heading,absf(car.heading))
					assert(game.cam.position.distance_to(car.to_global(spec.eye))<.002)
					assert(absf(car.position.x-3.5)<2.4)
					if t>2. and car.velocity==0.: break
				assert(car.velocity==0. and peak>2. and metres>at_brake and heading>.001)
				var result := Vector3(peak,metres-at_brake,metres)
				if hz==30: sample = result
				else: peak_error = maxf(peak_error,sample.distance_to(result))
				print("DRIVE ",spec.key," ",road," ",hz," peak/brake/total ",result," arc deg ",rad_to_deg(heading))
				for i in hz/2: game.drive(dt,Vector3.BACK,false,false)
				assert(car.velocity<-.25)
				for i in hz: game.drive(dt,Vector3.ZERO,true,false)
				assert(car.velocity==0.)
				game.command(KEY_E)
				for i in hz+3: game.move(dt)
				assert(not car.occupied and not car.swinging and game.hero.visible)
				game.command(KEY_E)
				for i in hz+3: game.move(dt)
				assert(car.occupied and not car.swinging)
		# 7 cm lip, then settle back to the measured deck at four hubs.
		var spring = car.handling.suspension
		spring.slabs.append(AABB(Vector3(1.,-.03,15.),Vector3(5.,.1,5.)))
		assert(car.restore({"p":Vector3(3.5,-.007,23.),"yaw":0.,"aboard":true,"view":true,"model":spec.key}))
		car.surface = 0
		game.weather = 1
		var incline := 0.
		var max_gap := 0.
		car.velocity = 4.
		for i in 120:
			game.drive(1./60.,Vector3(0,0,-.34),false,false)
			incline = maxf(incline,absf(spring.slope))
			for j in 4:
				var hub: Vector3 = car.wheels[j].global_position
				var delta: float = hub.y-car.Handling.RADIUS-spring.floor_y[j]
				assert(delta>-.001)
				max_gap = maxf(delta,max_gap)
		assert(incline>.003 and max_gap<.042)
		spring.slabs.pop_back()
		print("LIP ",spec.key," peak radians ",incline," gap ",max_gap)
		car.lever = true
		for i in 12: game.drive(1./60.,Vector3(.65,0,-1),false,true)
		assert(car.handbrake and car.handling.rear_lock>.95 and car.handling.braking)
		car.lever = false
		for i in 60: game.drive(1./60.,Vector3.ZERO,false,false)
		assert(car.handling.rear_lock==0. and absf(car.handling.slip)<.01)
	assert(peak_error<.015)
	times.sort()
	print("STEP us median/p95 ",times[times.size()/2]," ",times[ceili(.95*times.size())-1]," delta ",peak_error)
	game.free()
	for i in 4: await process_frame
	OS.delay_msec(160)
	print("PASS eight models x four surfaces x 30/60Hz including reverse and exit/reentry")
	quit()
