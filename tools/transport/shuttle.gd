extends "res://tools/transport/lanes.gd"
## Independent geometric checks on the same GLBs used by the physics world.
func audit():
	for family in ["estate","coach"]:
		for profile in ["mobile","mobile_far","pc"]:
			var model := Fleet.Winter.model(family,profile)
			assert(model.get_surface_count()==1)
			var data := model.surface_get_arrays(0)
			var count := PackedInt32Array([0,0,0,0])
			var low := PackedFloat32Array([1.,1.,1.,1.])
			for j in data[Mesh.ARRAY_VERTEX].size():
				var p: Vector3 = data[Mesh.ARRAY_VERTEX][j]
				var tag: Vector2 = data[Mesh.ARRAY_TEX_UV2][j]
				assert(p.is_finite() and tag.y>.39 and tag.y<=1.01)
				if fposmod(tag.x,1.)<.5: continue
				var k := int(p.z>0.)*2+int(p.x>0.)
				count[k]+=1
				low[k] = minf(low[k],p.y)
			assert(Array(count).min()>18 and Array(low).max()<.035 and data[Mesh.ARRAY_COLOR]!=null)
			print(family," ",profile," tris ",model.surface_get_array_index_len(0)/3," wheel vertices ",count)

func _run():
	audit()
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var box := BoxShape3D.new()
	box.size = Vector3(4.9,2.32,2.80)
	query.shape = box
	query.collision_mask = 1
	var winter: Fleet
	for child in city.get_children():
		if child is Fleet: winter = child
	for district in 8:
		assert(city.travel(district))
		if district==0: demo.player.position = Vector3(0,1,109)
		for tick in 4: await physics_frame
		assert(winter.visible and winter.district==district and winter.vans.size()==2)
		assert(winter.coach and winter.wagon)
		winter.set_physics_process(false)
		if district==0:
			box.size = Vector3(7.38,2.94,2.96)
			sweep(winter,-108.,108.,-Fleet.ALIGN)
			assert(winter.coach.visible and not winter.wagon.visible)
		else:
			box.size = Vector3(2.96,2.94,7.38)
			var space: PhysicsDirectSpaceState3D = winter.get_world_3d().direct_space_state
			for j in range(-158,259):
				query.transform = Transform3D(Basis.IDENTITY,winter.position+Vector3(winter.lane,1.55,j*.5))
				for hit in space.intersect_shape(query,12):
					if hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
						failures += 1
				samples += 1
			for hz in [30,60]:
				winter._dispatch(city,district)
				var blocked := Vector3(winter.lane,1.,winter.stop-winter.approach*7.)
				for i in 5*hz: winter._shuttle(1./hz,blocked,.7,false)
				assert(winter.bus_speed==0. and absf(winter.cursor-blocked.z)>=4.66)
				var reached := false
				for i in 22*hz:
					winter._physics_process(1./hz)
					if winter.wait>0. and not winter.served:
						reached = true
						assert(winter.bus_speed==0. and absf(winter.cursor-winter.stop)<.003)
					for vehicle in [winter.vans[0],winter.wagon]:
						if not vehicle.visible: continue
						var delta: Vector3 = vehicle.position-winter.coach.position
						assert(absf(delta.x)>4. or absf(delta.z)>4.87)
				assert(reached and winter.served)
		winter.set_physics_process(true)
	assert(failures==0)
	assert(city.travel(10))
	for i in 5: await physics_frame
	for vehicle in [winter.coach,winter.wagon]:
		assert(not vehicle.visible and vehicle.hull.collision_layer==0 and not vehicle.sound.active)
	print("PASS ",samples," shuttle envelopes, 7 shelter stops, north bypass, pedestrian yield and junctions 30/60")
	demo.queue_free()
	for i in 4: await process_frame
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
