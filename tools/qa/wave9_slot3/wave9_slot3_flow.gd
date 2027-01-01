extends "res://tools/m1/qualify.gd"
## Controlled pressure on the production Salt Bridge actor. This measures
## synchronous service cost, not scene frame time, rendering or device FPS.
func go():
	var hz := 30 if "--30" in args else 60
	Engine.physics_ticks_per_second = hz
	if not await start(): return
	await mount(51,1)
	var fleet = w.coast_traffic
	assert(fleet and fleet.vans.size()==6)
	var dt := 1./hz
	var initial:float = fleet.station[0]
	var crossing:Vector3 = fleet.sample(initial+40.).origin
	var parked := 0
	var first:float = 0.
	var least := INF
	var times := PackedInt64Array()
	var markers := {}
	for i in fleet.vans.size():
		var key:String = fleet.models[i]
		if not markers.has(key): markers[key] = {}
		markers[key][fleet.bodies[i].near.get_instance_id()] = true
		markers[key][fleet.bodies[i].far.get_instance_id()] = true
	var meshes := 0
	for k in markers: meshes += markers[k].size()
	for n in hz*80:
		var eye := crossing if n<hz*12 else crossing+Vector3.UP*9.
		var begin := Time.get_ticks_usec()
		fleet.advance(dt,eye,null,n>=hz*30 and n<hz*55)
		times.append(Time.get_ticks_usec()-begin)
		if n<hz*12:
			least = minf(least,fleet.vans[0].position.distance_to(crossing))
			if fleet.speed[0]<.12 and fleet.braking_for_player>0: parked+=1
			first = fleet.station[0]
		elif n==hz*20: assert(fleet.station[0]>first+32.)
		for i in fleet.vans.size():
			var at:float = fleet.station[i]
			var next:float = fleet.station[(i+1)%fleet.vans.size()]
			assert(fposmod(next-at,fleet.circuit)>7.1)
			var v:MeshInstance3D = fleet.vans[i]
			var ref:Transform3D = fleet.sample(at)
			var d := ref.origin.distance_to(eye)
			assert(v.visible==(d<fleet.SIGHT))
			assert(fleet.hulls[i].collision_layer==int(d<20.))
			if v.visible:
				assert(v.position.distance_to(ref.origin)<.01)
				assert(v.mesh==(fleet.bodies[i].near if d<36. else fleet.bodies[i].far))
	assert(parked>hz*3 and least>4. and first-initial>25.)
	assert(fleet.vans.size()==6 and fleet.get_child_count()==6)
	times.sort()
	print("POOL ",JSON.stringify({"hz":hz,"near_far_meshes":meshes,"types":markers.size(),
		"min_m":least,"wait_seconds":float(parked)/hz,"p50_us":times[times.size()/2],
		"p95_us":times[int(times.size()*.95)],"p99_us":times[int(times.size()*.99)],
		"station":fleet.station,"peak_us":times[-1]}))
	if "--candidate" in args: assert(meshes==markers.size()*2)
	var reference:WeakRef = weakref(fleet)
	current_scene.queue_free()
	await wait(10)
	assert(reference.get_ref()==null)
	print("WAVE9_SLOT3_FLOW_PASS ",hz)
	quit(0)
