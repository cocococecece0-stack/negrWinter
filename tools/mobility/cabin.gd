extends SceneTree
## Geometric visibility probe, no screenshots or image readback.
func _initialize(): call_deferred("_run")

func _occluded(m: MeshInstance3D, start: Vector3, end: Vector3) -> bool:
	var a := m.to_local(start)
	var b := m.to_local(end)
	var v := m.mesh.get_faces()
	for j in range(0,v.size(),3):
		if Geometry3D.segment_intersects_triangle(a,b,v[j],v[j+1],v[j+2])!=null: return true
	return false

func _run():
	assert(not FileAccess.file_exists("user://tide.cfg"))
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	root.size = Vector2i(1280,720)
	print("View ",root.get_visible_rect().size," ",root.size," FOV ",game.cam.fov)
	var car = game.car
	var missed := []
	var peak := 0.
	for tier in ["mobile","pc","far"]:
		var meshes = car.Coach.fittings(tier)
		assert(meshes.size()==(2 if tier=="far" else 16))
		var tris := 0
		for mesh: ArrayMesh in meshes.values():
			assert(mesh.get_surface_count()==1)
			var arrays := mesh.surface_get_arrays(0)
			for key in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_TANGENT,Mesh.ARRAY_NORMAL]:
				assert(arrays[key]!=null)
			for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]: assert(n.is_normalized())
			tris += mesh.surface_get_array_index_len(0)/3
		print("DONOR ",tier," surfaces ",meshes.size()," triangles ",tris)
	for id in car.Catalog.Fleet.size():
		car.Catalog.mount(car,id)
		game.hero.position = car.to_global(Vector3(-2.35,0,car.spec.seat.z-.064))
		game.command(KEY_E)
		for tick in 72: game.move(1./60.)
		var unit = car.coach
		var motion=game.get_node("MotionV2")
		motion._physics_process(1./60.)
		var rig:Skeleton3D=motion.body.actor.rig
		assert(not unit.driver and motion.body.actor.visible and rig.get_bone_count()==69)
		var face=motion.body.actor.garment
		if not car.cockpit: game.command(KEY_C)
		for day in [true,false]:
			game.day = day
			for weather in [1,0,2,1]:
				game.weather = weather
				game.atmosphere()
				for i in 70: game.drive(1./30.,Vector3.ZERO,true,false)
				assert((unit.film>.99)==(weather!=1))
				assert(absf(unit.screen.get_shader_parameter("phase")-car.sweep)<.001)
				motion._physics_process(1./30.)
				assert(motion.body.last_mode==2 and face.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and car.head[0].visible)
				assert(unit.cabin.cup and unit.cabin.steam.emitting==car.damp)
				assert(unit.cabin.snapshot(unit).wiper_rad==car.sweep)
				assert(game.cam.position.distance_to(car.to_global(car.spec.eye))<.002)
		for x in [-.066,.011,.046,.081]:
			var dst: Vector3 = unit.instrument.to_global(Vector3(x,0,.019))
			var uv: Vector2 = game.cam.unproject_position(dst)/root.get_visible_rect().size
			print(car.spec.key," gauge ",x," projected ",uv)
			if not Rect2(0,0,1,1).has_point(uv): missed.append([car.spec.key,x,"viewport"])
			for part in unit.instances:
				if part.name in ["Steer","Trim","Coach"] and _occluded(part,game.cam.position,dst):
					missed.append([car.spec.key,x,part.name])
		game.command(KEY_C)
		for turn in [-.7,0.,.7]:
			for i in 18: game.drive(1./60.,Vector3(turn,0,0),true,false)
			motion._physics_process(1./60.)
			assert(motion.body.last_mode==3 and face.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			for side in 2:
				var radius:float=unit.parts.Steer.get_aabb().size.x*.46
				var k:int=rig.find_bone("fore_l" if side==0 else "fore_r")
				var hand:Vector3=rig.get_bone_global_pose(k)*(motion.body.actor.basis_to_clip.inverse()*(Vector3.DOWN*.29))
				var grip:Vector3=motion.driver.grips[side]
				assert(absf(Vector2(grip.x-car.spec.column.x,grip.y-car.spec.column.y).length()-radius)<.008)
				peak=maxf(peak,maxf(motion.driver.error,hand.distance_to(grip)))
		for i in 30: game.drive(1./60.,Vector3.FORWARD,false,false)
		assert(unit.fabric.get_shader_parameter("kmh")==roundi(car.velocity*3.6))
		for i in 60: game.drive(1./60.,Vector3.ZERO,true,false)
		game.command(KEY_E)
		for i in 70: game.move(1./60.)
		motion._physics_process(1./60.)
		assert(not unit.driver and motion.body.last_mode==0 and game.hero.visible)
	print("INSTRUMENT obstructions ",missed," grip error m ",peak)
	assert(missed.is_empty() and peak<.022)
	game.free()
	for i in 5: await process_frame
	OS.delay_msec(160)
	print("PASS 8 cockpits, steering contact, 64 light and weather states, meshes, driver handover")
	quit()
