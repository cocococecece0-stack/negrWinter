extends SceneTree
## Ground streaming, weather, texture sharing, collision isolation and teardown.
const MAPS := {"ground_ch":1536, "ground_xyar":1536, "pressure_atlas":1024}

func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	var city = demo.districts
	city.signals = 255
	demo.player.set_physics_process(false)
	var starter: MultiMeshInstance3D
	for node in demo.get_node("WinterStreet").get_children():
		if node is MultiMeshInstance3D and node.multimesh.instance_count==2:
			starter = node
	assert(starter and starter.material_override is ShaderMaterial)
	for key in MAPS:
		var plate = city.basic.get_shader_parameter(key)
		assert(plate is Texture2D and plate.get_width()==MAPS[key] and plate.get_height()==MAPS[key])
		assert(plate==starter.material_override.get_shader_parameter(key))
		assert(plate==city.tiles[Vector2i.ZERO].get_node("SnowWalk").material_override.get_shader_parameter(key))
	var bank = city.get_node("MorozovSnowBanks")
	assert(bank is MultiMeshInstance3D and bank.get_child_count()==0)
	assert(bank.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(bank.multimesh.mesh.get_surface_count()==1)
	assert(bank.multimesh.mesh.surface_get_array_index_len(0)<=3*336)
	assert(bank.multimesh.mesh.get_aabb().size.z>9.99)
	var old = weakref(city.basic.get_shader_parameter("ground_ch"))
	for i in 8:
		assert(city.travel(i))
		var centre: Vector3 = city.point(i)
		demo.player.position = centre+Vector3(-4,.95,-32 if i==0 else 39)
		demo.player.rotation = Vector3.ZERO
		for frame in 3: await process_frame
		assert(bank==city.get_node("MorozovSnowBanks"))
		assert(bank.multimesh.visible_instance_count>0)
		# The dummy renderer returns identity on MultiMesh readback.
		var cuts = bank.placements(city,bank.last_eye,bank.last_look)
		assert(cuts.size()==bank.multimesh.visible_instance_count)
		for index in cuts.size():
			var origin: Vector3 = cuts[index].origin
			if DisplayServer.get_name()!="headless":
				assert(bank.multimesh.get_instance_transform(index).origin.is_equal_approx(origin))
			assert(origin.distance_to(demo.player.camera.global_position)<=37.1)
			if absf(origin.x-centre.x)<9.:
				assert(absf(origin.z-centre.z-(35. if i==0 else 15.))>7.)
		for mode in [1,2,0]:
			demo.get_node("Weather").set_weather(mode)
			var amount: float = city.basic.get_shader_parameter("frost")
			assert(is_equal_approx(amount,[.36,.53,.94][mode]))
			assert(is_equal_approx(amount,starter.material_override.get_shader_parameter("accumulation")))
			assert(is_equal_approx(amount,bank.material_override.get_shader_parameter("frost")))
		assert(old.get_ref()==city.basic.get_shader_parameter("ground_ch"))
	for i in [8,9,10]:
		assert(city.travel(i))
		for frame in 3: await process_frame
		assert(not city.has_node("MorozovSnowBanks"))
		assert(starter.material_override==demo.get_node("WinterStreet").materials.concrete)
		assert(city.basic.get_shader_parameter("frost")==0.)
		for key in MAPS: assert(city.basic.get_shader_parameter(key)==null)
	assert(city.travel(0))
	await process_frame
	assert(city.has_node("MorozovSnowBanks"))
	assert(starter.material_override.get_shader_parameter("ground_ch")==city.basic.get_shader_parameter("ground_ch"))
	print("PASS: eight winter districts, shared M10 and starting slabs, weather, bank bounds, three non-winter transfers and return")
	quit()
