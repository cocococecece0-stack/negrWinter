extends SceneTree
## Run with -- --touch and an empty XDG_DATA_HOME.
func _initialize(): call_deferred("_run")

func _run():
	assert(not FileAccess.file_exists("user://tide.cfg"))
	var scene:=load("res://native/main.tscn") as PackedScene
	var game=scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var car=game.car
	var speeds: Array[float]=[]
	for i in [1,2,3,4,5,6,7,0]:
		var model: Dictionary=car.Catalog.Fleet[i]
		game.hero.position=car.position+car.basis.z*3.78
		if game.mobile: assert(game.ui.touch.car_action()=="Сменить авто")
		game.command(KEY_E)
		assert(car.spec==model and not car.occupied)
		assert(car.wheels.size()==4 and car.head.size()==2 and car.pedals.size()==2)
		for far in [false,true,false]:
			car.coach.set_far(far)
			for part in car.coach.instances:
				if far and model.key=="pacific" and part.name in ["Plate","InnerL","InnerR","Trim","Steer"]:
					assert(part.mesh==null) # PR99 omits the unseen cabin on this LOD
					continue
				assert(part.mesh and part.material_override)
				assert(part.mesh.surface_get_format(0)&Mesh.ARRAY_FORMAT_TEX_UV)
			for wheel in car.wheels:
				var rim=wheel.get_child(0)
				var aabb: AABB=rim.global_transform*rim.mesh.get_aabb()
				assert(absf(aabb.position.y)<.003)
		game.hero.position=car.position+Vector3(-2.35,0,model.seat.z-.064)
		game.command(KEY_E)
		for frame in 75: game.move(1./60.)
		assert(car.occupied and not car.swinging)
		if not car.cockpit: game.command(KEY_C)
		for frame in 60: game.drive(1./60.,Vector3.FORWARD,false,true)
		assert(game.cam.position.distance_to(car.to_global(model.eye))<.004)
		assert(car.velocity>3. and car.status().lamps)
		speeds.append(car.velocity)
		game.command(KEY_E)
		assert(car.occupied and not car.swinging)
		game.command(KEY_F5)
		var where: Vector3=car.position
		game.free()
		game=scene.instantiate()
		root.add_child(game)
		game.set_process(false)
		game.set_physics_process(false)
		game.ui.toggle("")
		car=game.car
		assert(car.spec==model and car.position.distance_to(where)<.003)
		assert(car.occupied and car.cockpit and car.velocity==0.)
		game.command(KEY_E)
		for frame in 37: game.move(1./30.)
		assert(game.hero.visible and not car.occupied and not car.swinging)
	assert(speeds[1]<speeds[0] and speeds[0]<speeds[2] and speeds[2]<speeds[7])
	# The small hatch fits. A pillar just past its nose must prevent the
	# requested longer car from replacing it or moving the player.
	car.park()
	car.Catalog.mount(car,4)
	var before: Vector3 = car.position
	game.city.solids.append([AABB(before+Vector3(-.14,0,-2.22),Vector3(.28,2.,.06)),game])
	assert(not car.Handling.blocked(car,before,Vector3.RIGHT,Vector3.BACK))
	for id in [0,1,2,3,5,6,7]:
		assert(not car.Catalog.try_model(car,id,before,0.))
		assert(car.position==before and car.spec.key=="swiftlet")
	game.city.solids.pop_back()
	var legacy={"p":Vector3(3.5,0,23),"yaw":0.,"aboard":true,"view":false}
	assert(car.restore(legacy) and car.spec.key=="pacific")
	legacy.model="courier"
	game.city.solids.append([AABB(Vector3(3.,0.,22.),Vector3.ONE),game])
	assert(car.restore(legacy) and car.spec.key=="courier" and car.position.z!=23.)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tide.cfg"))
	print("PASS eight garage cycles, touch selector, hinge, tyres, camera, motion, safe recovery and legacy slot ",speeds)
	# Allow the mixer to consume queued stops after fixed-step runs.
	var end:=Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<end:
		OS.delay_msec(4)
		await process_frame
	quit()
