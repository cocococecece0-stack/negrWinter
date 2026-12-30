extends SceneTree

func _initialize(): call_deferred("_run")

func _run():
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var car = game.car
	var pool = car.convoy
	var seen := {}
	var count: int = pool.get_child_count()
	# Watch the two duties from the south end; stream out at the north turn.
	car.position = Vector3(6,0,128)
	for lap in 8:
		for i in 2:
			pool.along[i] = pool.RUN+pool.BEND-.05 if i==0 else pool.LOOP-.05
			pool.frames[i] = pool.sample(pool.along[i])
			pool.speed[i] = 2.
			pool.vans[i].visible = false
		pool.advance(1./30.,car,car.position,true)
		for i in 2:
			var shell = pool.bodies[i]
			assert(shell.key==pool.models[i] and shell.near.get_surface_count()==1)
			assert(pool.hulls[i].get_child(0).shape.size.is_equal_approx(shell.dimensions))
			seen[shell.key] = true
		assert(pool.get_child_count()==count)
		car.position.z = -20. if car.position.z>0. else 128.
	print("DUTIES ",seen.keys())
	assert(seen.size()==8)
	print("PASS out-of-view relief, fixed pool ",seen.keys())
	game.free()
	for i in 4: await process_frame
	OS.delay_msec(140)
	quit()
