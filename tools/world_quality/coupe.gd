extends SceneTree

func _initialize(): call_deferred("_run")

func _run():
	var game = load("res://native/main.tscn").instantiate()
	game.args.append("--mesh-inventory")
	root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var vehicle = game.car
	var pad = game.ui.touch
	for s in [-1,1]:
		game.hero.position = vehicle.position+Vector3.RIGHT*2.35*s
		pad.refresh()
		pad.press(KEY_E)
		assert(vehicle.occupied and vehicle.swinging==s)
		var door = vehicle.leaves[s]
		var ref: Vector3 = door.position
		var latch := Vector3(s*.969,.805,.25)
		var unit: Node3D = door.get_child(0)
		assert(unit.to_global(latch).distance_to(vehicle.to_global(latch))<.001)
		for frame in 22: game.move(1./60.)
		assert(door.position==ref and door.rotation.y*s>.2)
		assert(vehicle.leaves[-s].rotation.y==0.)
		assert((vehicle.to_local(unit.to_global(latch)).x-latch.x)*s>.16)
		for frame in 40: game.move(1./60.)
		assert(vehicle.swinging==0 and door.rotation.y==0.)
		assert(unit.to_global(latch).distance_to(vehicle.to_global(latch))<.001)
		pad.refresh()
		pad.press(KEY_E)
		assert(not vehicle.occupied and vehicle.swinging)
		for frame in 36: game.move(1./30.)
		assert(not vehicle.swinging)
	print("PASS both Pacific door assemblies open away from body and re-latch on native touch entry/exit")
	game.free()
	for i in 3: await process_frame
	quit()
