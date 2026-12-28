extends SceneTree
## Run headless and also with a renderer to exercise real MultiMesh buffers.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const Stream = preload("res://native/morozov_props/street_stream.gd")

func _initialize():
	call_deferred("_run")

func _record(p: Vector3i, s: Vector3i) -> PackedFloat32Array:
	return PackedFloat32Array([s.x*.001,0,0,p.x*.001,0,s.y*.001,0,p.y*.001,
		0,0,s.z*.001,p.z*.001,.1,.2,.3,.4,.75,.0,.0,1.])

func _filter_test():
	for central in [true,false]:
		var spec := Stream._lamps(central)
		assert(spec.size()==(16 if central else 32))
		var src := PackedFloat32Array()
		var expected := PackedFloat32Array()
		for p in spec:
			var unrelated := _record(p,Vector3i(2,4,3))
			src.append_array(unrelated)
			expected.append_array(unrelated)
			src.append_array(_record(p,spec[p]))
		assert(Stream.compact(src,spec)==expected)
		src[Stream.STRIDE+2] = .03
		assert(Stream.compact(src,spec)==src)
		src[Stream.STRIDE+2] = 0.
		src.resize(src.size()-Stream.STRIDE)
		assert(Stream.compact(src,spec)==src)

func _garden_test(demo):
	var yard: Node = demo.get_node("Interiors/SnowGardens")
	var counts := {}
	for batch in yard.get_children():
		var mesh_path: String = batch.multimesh.mesh.resource_path
		var name := mesh_path.get_file().get_basename()
		var tier := "far" if batch.visibility_range_begin>0. else "near"
		assert(batch.custom_aabb.has_volume())
		counts[name+tier] = counts.get(name+tier,0)+batch.multimesh.visible_instance_count
	assert(counts=={"seatnear":4,"seatfar":4,"railnear":8,"railfar":8})
	var posts: MultiMeshInstance3D = demo.get_node("StreetDressing/CurbPosts")
	assert(posts.multimesh.mesh.resource_path.ends_with("/post.obj"))
	assert(posts.multimesh.visible_instance_count==24)
	assert(posts.custom_aabb.has_volume())

func _receiver_test(city,id: int):
	var origin: Vector3 = city.STOPS[id]
	var tile: StaticBody3D = city.tiles[city.center]
	var station: Node3D = tile.get_node("WaitingRoom")
	var receiver: MeshInstance3D = station.get_node("Receiver")
	assert(receiver.global_position.is_equal_approx(city.relay(id)+Vector3.RIGHT*signf(origin.x)*1.84))
	assert(receiver.get_node("Distant").custom_aabb==receiver.custom_aabb)
	var records := Stream.Transit.receiver(origin)
	assert(records.size()==12)
	var walls := Stream.Transit.panels(origin)
	assert(walls.size()==4)
	records.merge(walls)
	var frame: MeshInstance3D = station.get_node("Shelter")
	var board: MeshInstance3D = station.get_node("Timetable")
	assert(station.has_node("Bench") and board.has_node("Routes"))
	assert(board.global_basis.z.dot(Vector3.BACK)>.999)
	assert(frame.global_basis.x.dot(Vector3.BACK)>.999)
	var shapes := 0
	for child in tile.get_children():
		if not child is CollisionShape3D or not child.shape is BoxShape3D: continue
		var key := Vector3i((child.position*1000.).round())
		if not records.has(key): continue
		assert(not child.disabled)
		assert(Vector3i((child.shape.size*1000.).round())==records[key])
		shapes += 1
	assert(shapes==6)

func _cargo_test(stream,city,id: int):
	if id!=3:
		assert(stream._cargo==null)
		return
	var cargo = stream._cargo
	assert(cargo.poses.size()==200 and cargo.colours.size()==200)
	assert(cargo.batches.size()==2 and cargo.batches[0].multimesh.use_custom_data)
	assert(cargo.shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert(cargo.shadow.multimesh.visible_instance_count>0 and cargo.shadow.multimesh.visible_instance_count<200)
	var records := Stream.Port.footprint()
	var expected := {}
	for tile in city.tiles.values():
		assert(tile.has_meta("port_boxes"))
		var count := 0
		for shape in tile.get_children():
			if not shape is CollisionShape3D or not shape.shape is BoxShape3D: continue
			var key := Vector3i((shape.position*1000.).round())
			if records.has(key):
				assert(shape.shape.size==Vector3(3,3,12) and not shape.disabled)
				expected[Vector3i((shape.global_position*1000.).round())] = true
				count += 1
		assert(count==8)
	for pose in cargo.poses:
		assert(expected.erase(Vector3i(((pose.origin+Vector3.UP*1.5)*1000.).round())))
	assert(expected.is_empty())

func _run():
	_filter_test()
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	_garden_test(demo)
	var city = demo.districts
	var stream: Node = city.get_node("MorozovProps")
	var rendered := DisplayServer.get_name()!="headless"
	for id in 8:
		assert(city.travel(id))
		demo.player.set_physics_process(false)
		await process_frame
		await process_frame
		assert(city.tiles.size()==25)
		assert(stream._poses.size()==1 and stream._poses.has(id),str(id))
		var count: int = stream._poses[id].size()
		assert(count==(196 if id==0 else 200))
		var retired := 0
		for tile in city.tiles.values():
			assert(tile.has_meta("street_lamps"))
			for batch in tile.get_children():
				if not batch is MultiMeshInstance3D or batch.material_override!=city.basic: continue
				var mm: MultiMesh = batch.multimesh
				if rendered:
					assert(mm.visible_instance_count>0)
					retired += mm.instance_count-mm.visible_instance_count
		_receiver_test(city,id)
		_cargo_test(stream,city,id)
		if rendered: assert(retired==count*4+16+(200 if id==3 else 0))
		var weather = demo.get_node("Weather")
		for mode in [1,2,0]:
			weather.set_weather(mode)
			assert(stream._batches[id][0].material_override.get_shader_parameter("service_power")==float(mode==1))
		var shown := 0
		for batch in stream._batches[id]:
			if batch.visible: shown += batch.multimesh.visible_instance_count
		assert(shown>0 and shown<=count)
		print("STREET ",id," lamps=",count," retired=",retired," visible=",shown)
	city.signals = 255
	assert(city.travel(8))
	await process_frame
	await process_frame
	assert(stream._batches.is_empty() and stream._poses.is_empty())
	assert(city.travel(0))
	await process_frame
	await process_frame
	assert(stream._poses[0].size()==196)
	demo.free()
	print("PASS: 8 districts, lamps, garden, relay colliders, complete and partial swaps, release and revisit")
	quit()
