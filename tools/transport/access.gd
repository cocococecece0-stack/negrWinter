extends SceneTree
## Launch in a fresh XDG_DATA_HOME only. Never overwrite an existing slot.
func _initialize(): call_deferred("_run")

func _run():
	if FileAccess.file_exists("user://tide.cfg"):
		push_error("Requires empty user data")
		quit(2)
		return
	var scene := load("res://native/main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var car = game.car
	game.hero.position = car.position+Vector3.LEFT*2.35
	game.command(KEY_E)
	var start: Vector3 = car.position
	assert(car.handling.suspension.slabs.size()>=4)
	for tyre in car.wheels: assert(absf(tyre.global_position.y-.438)<.001)
	for i in 30:
		game.move(1./60.)
		assert(car.position==start and car.occupied)
	var door = car.leaves[-1]
	assert(door.get_node("DoorVolume").global_basis.z.x<-.65)
	for i in 32: game.move(1./60.)
	assert(not car.swinging and not game.hero.visible)
	game.command(KEY_C)
	for i in 60: game.drive(1./60.,Vector3.FORWARD,false,false)
	assert(car.velocity>5. and car.cockpit)
	var parked: Vector3 = car.position
	game.command(KEY_F5)
	game.free()
	game = scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	car = game.car
	assert(car.occupied and car.cockpit and car.velocity==0.)
	assert(car.position.distance_to(parked)<.002)
	for s in [-1.,1.]:
		var pillar: Vector3 = car.position+Vector3(1.54*s,0,.31)
		game.city.solids.append([AABB(pillar-Vector3(.08,0,.08),Vector3(.16,2.,.16)),game])
		assert(not car.blocked(car.position+Vector3.RIGHT*s*2.35,.39))
	game.command(KEY_E)
	assert(car.occupied and not car.swinging)
	game.city.solids.pop_back()
	game.command(KEY_E)
	assert(car.swinging==1)
	for i in 30: game.move(1./30.)
	assert(not car.occupied and game.hero.visible and game.hero.position.x>car.position.x+2.3)
	game.command(KEY_E)
	for i in 30: game.move(1./30.)
	assert(car.occupied and not car.swinging)
	game.travel(0)
	assert(not car.occupied and game.hero.visible)
	# Measure the transition onto the actual raised concrete beside the GT.
	car.position = Vector3(7.72,0.,38.)
	car.heading = 0.
	car.park()
	assert(car.handling.suspension.bank>0.)
	for tyre in car.wheels:
		var floor_y: float = car.handling.suspension.height(tyre.global_position)
		assert(absf(tyre.global_position.y-floor_y-.438)<.008)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tide.cfg"))
	print("PASS swept doors, blocked exit, alternate exit, re-entry, map reset, disk resume at ",parked)
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
