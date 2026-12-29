extends RefCounted
static func cases(test,room):
	var f=test.stream.active
	var s=f.stock
	var query:= PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	query.exclude=[s.solids.get_rid(),s.front.get_rid()] if s.front else [s.solids.get_rid()]
	for box in s.solids.get_children():
		query.shape=box.shape.duplicate()
		query.shape.size-=Vector3.ONE*.036
		query.transform=box.global_transform
		for hit in test.p.get_world_3d().direct_space_state.intersect_shape(query):
			test.check(false,"stock contact "+str(box.global_position)+" "+str(hit.collider.get_path()))
	test.check(s.pieces.mesh.get_surface_count()==1,"one fitted batch")
	if not s.front: return
	test.check(not test.demo.world.states.has(s.id),"no passive states")
	var at: Vector3=s.front.to_global(s.handle)
	var stand: Vector3=at+s.front.global_basis.z*1.54
	var wide: Vector3=stand+s.front.global_basis.z*.88
	print("CAM ",room," ",f.desk.name," v",s.version," wide ",Vector3(wide.x,s.global_position.y+1.55,wide.z)," near ",Vector3(stand.x,s.global_position.y+1.55,stand.z)," aim ",at)
	test.check(s.pieces.mesh.get_aabb().size.length()<30.,"finite room")
	var start: Vector3=test.p.position
	# Approach in the aisle. The second flat has its pantry opposite the sewing desk.
	if room=="morozov/flat02":
		await test.go(Vector3(-15.,0.,6.1))
		await test.go(Vector3(-15.,0.,7.45))
	await test.go(stand)
	test.aim_at(at)
	await test.ticks(2)
	test.check(f.aim(test.p)==5,"front aim")
	var initial: int=test.demo.world.events.size()
	test.tap("USE")
	await test.ticks(36)
	test.check(s.amount==1. and s.opened,"travel")
	test.check(test.demo.world.events.size()==initial+1,"one extra event")
	test.aim_at(s.front.to_global(s.handle))
	await test.ticks(2)
	test.check(f.aim(test.p)==5,"open front aim")
	test.tap("REWIND")
	await test.ticks(36)
	test.check(s.amount==0. and not s.opened,"return")
	test.check(test.demo.world.events.size()==initial,"history")
	if room=="morozov/flat02":
		await test.go(Vector3(-15.,0.,7.45))
		await test.go(Vector3(-15.,0.,6.1))
	await test.go(start)
