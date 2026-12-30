extends SceneTree
## Run --headless --fixed-fps 60 -s native/tests/test_severny.gd [-- --touch]
const Demo = preload("res://native/morozov_destructible_demo.tscn")

func _initialize():
	call_deferred("_run")

func _run():
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	assert(city.travel(0))
	demo.player.set_physics_process(false)
	await physics_frame
	var south: Node3D = city.tiles[Vector2i.ZERO]
	var north: Node3D = city.tiles[Vector2i(0,1)]
	assert(south.has_node("M10/Route") and south.has_node("WaitingRoom"))
	assert(south.has_node("StationStreetScan"))
	var weather = demo.get_node("Weather")
	for tile in [south,north]:
		var snow: MeshInstance3D = tile.get_node("SnowWalk")
		assert(snow.mesh.get_surface_count()==1)
		assert(snow.material_override.get_shader_parameter("snow").get_width()==1024)
		var a := snow.mesh.surface_get_arrays(0)
		for normal in a[Mesh.ARRAY_NORMAL]: assert(normal.y>.5)
		assert(tile.get_node("StreetFurniture").get_child_count()>=5)
	for path in [south.get_node("Severny14"),north.get_node("Severny16"),north.get_node("Severny17")]:
		var close: MeshInstance3D = path.get_node("Skin")
		var far: MeshInstance3D = path.get_node("SkinFar")
		assert(close.visibility_range_end==far.visibility_range_begin)
		assert(close.mesh.get_surface_count()==1 and far.mesh.get_surface_count()==1)
		assert(close.mesh.surface_get_array_index_len(0)>far.mesh.surface_get_array_index_len(0))
		var arrays := close.mesh.surface_get_arrays(0)
		assert(arrays[Mesh.ARRAY_TEX_UV2].size()==arrays[Mesh.ARRAY_VERTEX].size())
		assert(arrays[Mesh.ARRAY_TANGENT].size()==4*arrays[Mesh.ARRAY_VERTEX].size())
		assert(close.mesh.get_aabb().size.y>18. and close.mesh.get_aabb().size.z>1.8)
		for mode in [1,2,0]:
			weather.set_weather(mode)
			assert(close.material_override.get_shader_parameter("night")==float(mode==1))
	var probe := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .33
	shape.height = 1.78
	probe.shape = shape
	probe.exclude = [demo.player.get_rid()]
	var space := south.get_world_3d().direct_space_state
	for i in 201:
		probe.transform = Transform3D(Basis.IDENTITY,Vector3(-8.21,.99,21.+.5*i))
		assert(space.intersect_shape(probe,1).is_empty(),"obstructed sidewalk at "+str(i))
	assert(city.travel(1))
	await process_frame
	await process_frame
	assert(not is_instance_valid(south) and not is_instance_valid(north))
	for tile in city.tiles.values(): assert(not tile.has_node("SnowWalk"))
	assert(city.travel(0))
	assert(city.tiles[Vector2i.ZERO].has_node("Severny14"))
	demo.free()
	# The return trip starts transport/motor.ogg immediately before cleanup.
	# Let the audio thread release its playback even with --fixed-fps.
	var until := Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	print("PASS: three Severny elevations, walk normals, LOD, weather, M10, 201 capsule positions and streaming")
	quit()
