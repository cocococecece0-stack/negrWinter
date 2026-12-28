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
		if rendered: assert(retired==count*4)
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
	print("PASS: 8 districts, lamp grouping, partial and complete replacement, release and revisit")
	quit()
