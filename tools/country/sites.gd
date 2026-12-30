extends SceneTree
const G=preload("res://native/country/geo.gd")
func _initialize(): call_deferred("go")
func go():
	var d=load("res://native/morozov_destructible_demo.tscn").instantiate()
	d.sandbox_run=true
	root.add_child(d)
	d.mission._set_stage(3)
	d.mission._process(.016)
	d.transit.toggle()
	d.transit.choose(0)
	var c=d.districts
	var w=c.country
	var p=d.player
	G.prepare()
	for at in [Vector3(-1234,-5,6232),Vector3(1054,-22,8180),Vector3(5988,219,4090),Vector3(180,-30,7160),Vector3(5730,8,2620),Vector3(-2300,1,6070)]:
		p.position=at-G.SHIFT[w.frame]
		p.velocity=Vector3.ZERO
		for i in 9: await physics_frame
		print("SITE ",at," ",w.sites.live.keys()," ",w.sites.action()," ",w.flora.trees)
		if at.x< -1200 and at.z==6232:
			var house=w.sites.live[0]
			for z in [-4.,-2.,0.,2.,4.]:
				var q:Vector3=house.to_global(Vector3(0,1,z))
				var probe:=PhysicsShapeQueryParameters3D.new()
				probe.shape=p.get_child(0).shape
				probe.transform=Transform3D(Basis.IDENTITY,q)
				probe.collision_mask=1
				assert(p.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(),str(z))
			p.position=house.to_global(Vector3(-2,1,-1.65))
			await physics_frame
			await physics_frame
			assert(p.interact_aimed() and d.world.progress.stove_v1)
		if at.x==1054: assert(p.interact_aimed() and d.world.progress.lightwatch_v1)
		if at.x==5988: assert(p.interact_aimed() and d.world.progress.echo_v1)
	var lots:=[]
	for spec in G.Compounds.LOTS:
		if not spec[0] in lots: lots.append(spec[0])
	assert(lots.size()==8)
	for id in ["beacon","wayhouse","array","inundated","vault","shelter"]+w.sites.ANNEX+lots:
		var mesh:Mesh=w.sites.mesh_for(id)
		var arrays:=mesh.surface_get_arrays(0)
		assert(mesh.get_surface_count()==1 and arrays[Mesh.ARRAY_COLOR] and arrays[Mesh.ARRAY_TEX_UV] and arrays[Mesh.ARRAY_NORMAL] and arrays[Mesh.ARRAY_TANGENT])
		print("KIT ",id," ",arrays[Mesh.ARRAY_INDEX].size()/3," triangles")
	d.queue_free()
	for i in 4: await process_frame
	print("SITES PASS")
	quit()
