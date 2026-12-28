extends SceneTree
## Uses the production scene and a deliberately overcrowded local stress fixture.
## Never writes a real slot, needs no renderer readback in headless mode.
const Props = preload("res://native/environment/props.gd")

func _initialize():
	call_deferred("_run")

func _stress(pool: Props, host: Node3D):
	var start := pool.registered_count()
	var fixture := Node3D.new()
	host.add_child(fixture)
	var at := Vector3(-900.,.36,-800.)
	var shape := BoxMesh.new()
	shape.size = Vector3(.46,.67,.32)
	for j in Props.LIMIT+4:
		var probe := MeshInstance3D.new()
		probe.mesh = shape
		probe.position = at+Vector3.LEFT*(j*.007)
		fixture.add_child(probe)
		Props.bind(probe,"Sack",[probe.transform])
	assert(pool.registered_count()==start+Props.LIMIT+4)
	var point := at+Vector3.BACK*.58
	assert(pool.impulse(point,Vector3.FORWARD*5.)==Props.LIMIT)
	assert(pool.active_count()==Props.LIMIT)
	var first: Node3D = pool.active[0].item.node
	var rest := first.transform
	pool.simulate(.08,point)
	var support := Vector3.DOWN*shape.size.y*.5
	var delta := first.transform*support-rest*support
	assert(delta.y>0. and delta.y<.04)
	var slide := Vector2(delta.x,delta.z).length()
	assert(slide>.06 and slide<.181)
	for i in 240: pool.simulate(1./60.,point+Vector3.RIGHT*3.)
	assert(first.transform==rest and pool.active_count()==0)
	assert(pool.impulse(point,Vector3.FORWARD*3.)>0)
	pool.simulate(.07,point)
	host.world.rewind_sector()
	assert(first.transform==rest and pool.active_count()==0)
	pool.impulse(point,Vector3.FORWARD*7.)
	fixture.free()
	assert(pool.active_count()==0 and pool.registered_count()==start)
	assert(pool.spare.size()==Props.LIMIT)

func _probe(pool: Props, target: String):
	for batch in pool.batches.values():
		for item in batch.values():
			if item.kind!=target or not item.node.is_visible_in_tree(): continue
			var point: Vector3 = item.centre+Vector3.BACK*(item.half.z+.43)
			assert(pool.impulse(point,Vector3.FORWARD*6.)>0)
			pool.simulate(.072,point)
			var found := false
			for spring in pool.active:
				if spring.item==item:
					found = true
					assert(spring.travel.length()>.15 and spring.travel.length()<=1.001)
			assert(found)
			if item.kind=="PR_Pannier":
				assert(item.loads.size()==2 and item.loads[0].poses.size()+item.loads[1].poses.size()==8)
			if not item.near_batch: assert(item.node.transform!=item.rest)
			for j in 165: pool.simulate(1./30.,point+Vector3.RIGHT*4.)
			assert(pool.active_count()==0)
			if not item.near_batch: assert(item.node.transform==item.rest)
			return
	assert(false,"No eligible streamed prop: "+target)

func _run():
	root.disable_3d = true
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	var pool: Props = demo.get_node("Climate/PropResponse")
	_stress(pool,demo)
	var baseline := 0
	var cases := {0:"ServiceLeaf",8:"painted_wooden_bench",9:"Seat",10:"PR_Ewer"}
	for district in [0,8,9,10,0]:
		assert(demo.districts.travel(district))
		await process_frame
		await process_frame
		var before: int = demo.world.events.size()
		_probe(pool,cases[district])
		if district==10: _probe(pool,"PR_Pannier")
		assert(demo.world.events.size()==before)
		if district==0:
			if baseline>0: assert(pool.registered_count()==baseline)
			baseline = pool.registered_count()
		print("district ",district," registered ",pool.registered_count()," hit ",cases[district])
	assert(pool.peak_active==Props.LIMIT)
	print("PASS: contact, recovery, rewind, saturation and teardown across four cities")
	quit()
