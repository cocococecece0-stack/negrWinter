extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	var city = demo.districts
	city.signals = 255
	var mobile := preload("res://native/morozov_visual_profile.gd").mobile()
	for id in 8:
		assert(city.travel(id))
		demo.player.set_physics_process(false)
		await process_frame
		await process_frame
		var stream = city.get_node("MorozovProps")
		var tile = city.tiles[city.CENTERS[id]]
		var estate: MeshInstance3D = tile.get_node("UtilityEstate")
		assert(estate.mesh.surface_get_array_index_len(0)==3*(7652 if mobile else 14368))
		assert(estate.get_node("Distant").mesh.surface_get_array_index_len(0)==4392)
		assert(estate.visibility_range_end==estate.get_node("Distant").visibility_range_begin)
		var coach: MeshInstance3D = tile.get_node("CrewCoach")
		assert(coach.mesh.get_surface_count()==1)
		assert(coach.mesh.surface_get_array_index_len(0)==3*(7224 if mobile else 12892))
		assert(coach.get_node("Saloon").mesh.surface_get_array_index_len(0)==24)
		assert(coach.get_node("Distant").mesh.surface_get_array_index_len(0)==3876)
		assert(coach.visibility_range_end==coach.get_node("Distant").visibility_range_begin)
		assert(absf(coach.mesh.get_aabb().position.y+coach.position.y+.091)<.04)
		var paired := 0
		for shape in tile.get_children():
			if shape is CollisionShape3D and shape.position.distance_to(coach.position+Vector3.UP*1.531)<.001:
				assert(shape.shape.size.is_equal_approx(Vector3(2.381,2.684,7.091)))
				paired += 1
		assert(paired==1)
		for param in ["die_gl","die_orm"]:
			var map: Texture2D = coach.material_override.get_shader_parameter(param)
			assert(map.get_size()==Vector2(512,512) and map.get_image().has_mipmaps())
		var local: ReflectionProbe = stream._forecourt.probe
		if mobile or RenderingServer.get_current_rendering_method()!="forward_plus":
			assert(local==null)
		else:
			assert(local.box_projection and local.update_mode==ReflectionProbe.UPDATE_ONCE)
		var anchors: Vector4 = city.basic.get_shader_parameter("parked_xz")
		assert(anchors.is_equal_approx(Vector4(coach.global_position.x,coach.global_position.z,estate.global_position.x,estate.global_position.z)))
		var grove = stream._verge
		assert(grove.trees.size()>0)
		var eye: Vector3 = grove.trees[0].origin
		var planes: Array[Plane] = []
		grove.visible(eye,planes)
		assert(grove.crown.visible and grove.crown.multimesh.visible_instance_count>0)
		var far: Mesh = grove.skyline.multimesh.mesh
		assert(far.surface_get_array_index_len(0)+far.surface_get_array_index_len(1)==906)
		print("V4 ",city.NAMES[id]," trees=",grove.trees.size()," coach=",coach.position)
	assert(city.travel(8))
	await process_frame
	await process_frame
	assert(not city.get_node("MorozovProps")._forecourt.probe)
	for tile in city.tiles.values(): assert(not tile.has_node("CrewCoach") and not tile.has_node("UtilityEstate"))
	demo.free()
	print("MOROZOV_V4_PASS")
	quit()
