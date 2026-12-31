extends SceneTree
## Real KEY_E path, reserved swept bay, moving load, restart and LOD churn.
func _initialize(): call_deferred("_run")

func _run():
	assert(not FileAccess.file_exists("user://tide.cfg"))
	var scene := load("res://native/main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var car = game.car
	for i in 2:
		game.hero.position = car.to_global(Vector3(0,0,3.88))
		game.command(KEY_E)
	assert(car.spec.key=="courier")
	var coach = car.coach
	for gate in coach.gates:
		assert(gate.get_child_count()==3)
		for m in gate.get_children(): assert(m.mesh and m.material_override)
	var left: Vector3 = car.to_global(Vector3(-1.55,0.,3.66))
	var right: Vector3 = car.to_global(Vector3(1.55,0.,3.66))
	game.hero.position = left
	var pin := AABB(car.to_global(Vector3(.35,.45,3.39)),Vector3(.05,.5,.05))
	game.city.solids.append([pin,game])
	game.command(KEY_E)
	assert(not coach.extended())
	game.city.solids.pop_back()
	game.command(KEY_E)
	assert(coach.extended() and not coach.belts.visible)
	for i in 30: game.move(1./60.)
	assert(coach.gates[0].rotation.y< -1. and is_equal_approx(coach.tray.position.z,2.34))
	game.hero.position = car.to_global(Vector3(0,0,3.65))
	var stop: float = coach.travel
	for i in 5: game.move(1./60.)
	assert(coach.travel==stop)
	game.hero.position = left
	for i in 50: game.move(1./30.)
	assert(coach.tray.position.z>3.36 and coach.gates[1].rotation.y>1.59)
	assert(not car.access(-1,game.hero,true))
	assert(car.cargo_action(left)=="Стянуть ремни")
	if game.mobile:
		game.ui.touch.refresh()
		assert(game.ui.touch.car_action()=="Стянуть ремни")
		game.ui.touch.press(KEY_E)
	else: game.command(KEY_E)
	assert(coach.belts.visible and car.strapped)
	game.hero.position = right
	game.command(KEY_E)
	for i in 49: game.move(1./30.)
	assert(not coach.extended() and coach.gates[0].rotation.y==0.)
	game.hero.position = car.to_global(Vector3(-2.35,0,car.spec.seat.z-.064))
	game.command(KEY_E)
	for i in 60: game.move(1./60.)
	assert(car.occupied)
	for i in 60: game.drive(1./60.,Vector3.FORWARD,false,true)
	assert(car.velocity>3. and coach.trunk.position==Vector3.ZERO)
	game.command(KEY_F5)
	game.free()
	game = scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.music.stop()
	car = game.car
	assert(car.strapped and car.coach.belts.visible and car.occupied and car.velocity==0.)
	car.park()
	car.strapped = false
	car.coach.reset_bay()
	var peak := 0.
	for i in 90:
		car.step(1./30.,Vector3.FORWARD,i>36,true,true)
		var at: Vector3 = car.coach.trunk.position
		peak = maxf(absf(at.z),peak)
		assert(absf(at.z)<.074 and absf(at.x)<.082)
	assert(peak>.046 and car.coach.film==1.)
	car.park()
	var counts := []
	for lap in 4:
		for i in [3,0,4,5,6,7,1,2]:
			car.Catalog.mount(car,i)
			for far in [true,false]:
				car.coach.set_far(far)
				if car.spec.has("trim_atlas"): assert(car.coach.lining==car.coach.fabric)
				elif car.coach.cockpit_finish:
					assert(car.coach.lining==car.coach.cockpit_finish)
					for layer in ["liner_diff","liner_normal","liner_orm"]:
						assert((car.coach.lining.get_shader_parameter(layer)==null)==far)
				else: assert((car.coach.lining.normal_texture==null)==far)
				for part in car.coach.details:
					if far and part.name not in ["BrakeL","BrakeR"]: assert(part.mesh==null)
					else: assert(part.mesh and part.material_override)
		counts.append(car.find_children("*","Node",true,false).size())
	assert(counts.min()==counts.max())
	print("PASS door interlock, cargo slide, straps, F5 restart, unsecured travel ",peak," m, 32 mounts, 64 LOD changes ",counts)
	game.free()
	for i in 5: await process_frame
	OS.delay_msec(160)
	quit()
