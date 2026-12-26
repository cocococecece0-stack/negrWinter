extends SceneTree

## Asset contract test, independent of display/GPU, runnable with:
## godot --headless --path . --script res://native/tests/test_city_art.gd
var failures := PackedStringArray()


func verify(result: bool, reason: String) -> void:
	if not result:
		failures.push_back(reason)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var city := preload("res://native/city.gd").new()
	root.add_child(city)
	for asset in ["white_sandstone_bricks","cobblestone_floor_03"]:
		for channel in ["diff","nor_gl","arm"]:
			var tex: Texture2D = city.texture(asset, channel)
			verify(tex != null, asset + "/" + channel + " not imported")
			if tex:
				verify(tex.get_size() == Vector2(2048,2048),asset + "/" + channel + " not native 2K")
	for id in city.SCAN_NAMES:
		var mesh: ArrayMesh = city.scans[id]
		verify(mesh != null and mesh.get_surface_count() == 1, str(id)+" GLB missing")
		var arrays := mesh.surface_get_arrays(0)
		verify(arrays[Mesh.ARRAY_INDEX].size() >= 3, str(id)+" has no faces")
		verify(arrays[Mesh.ARRAY_TANGENT] != null, str(id)+" lost normal-map tangents")
	var transforms := 0
	var fronts := 0
	for tower in city.towers:
		var front = tower.get_node_or_null("QuaysideFront")
		verify(front != null, "missing street-level storefront")
		if front:
			fronts += 1
			for member in front.get_children():
				if member is MultiMeshInstance3D:
					transforms += member.multimesh.instance_count
					verify(member.visibility_range_end > 0., "unculled near detail")
	verify(fronts == 14, "14 façades must follow their building parent")
	verify(transforms >= 2400, "missing façade mesh detail and shop interiors")
	verify(city.woodlands.tree_count > 850, "sparse woodland")
	verify(city.woodlands.grass_count > 2000, "groundcover missing")
	verify(city.woodlands.tree_meshes.size() == 8, "native tree variants or levels missing")
	for key in city.woodlands.tree_meshes.keys():
		var tree_mesh: ArrayMesh = city.woodlands.tree_meshes[key]
		verify(tree_mesh.get_surface_count() == 2, key + " must contain trunk and foliage")
		var leaf_material: StandardMaterial3D = tree_mesh.surface_get_material(1)
		verify(leaf_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, key + " must have masked leaf silhouettes")
		verify(leaf_material.albedo_texture.get_size() == Vector2(1024,512), key + " photo-leaf texture lost")
		var near_count := tree_mesh.surface_get_array_index_len(0) + tree_mesh.surface_get_array_index_len(1)
		if key.ends_with("_far"):
			var twin = city.woodlands.tree_meshes[key.replace("_far","_near")]
			verify(near_count * 3 < twin.surface_get_array_index_len(0)+twin.surface_get_array_index_len(1), key + " distant foliage too expensive")
	print("WOODLANDS: %d trees · %d grass patches · 8 native near/far meshes" % [city.woodlands.tree_count,city.woodlands.grass_count])
	verify(city.streetscape.lamp_count == 34, "missing real street fixtures")
	verify(city.streetscape.cafe_count >= 8, "terrace props missing")
	verify(city.streetscape.facade_parts.size() == 6 and city.streetscape.facade_sections > 140, "authentic windows and mouldings missing")
	var bulb_matched := false
	for j in city.streetscape.lamp_mesh.get_surface_count():
		if city.streetscape.lamp_mesh.surface_get_material(j) == city.streetscape.lamp_glow:
			bulb_matched = true
	verify(bulb_matched, "imported lamp bulb is not bound to light controls")
	var flame_energy: float = city.flame.emission_energy_multiplier
	city.set_daylight(true)
	verify(city.streetscape.lamp_glow.emission_energy_multiplier < .1, "day bulb is too bright")
	for light in city.streetscape.light_sources:
		verify(not light.visible, "day street light still on")
	verify(city.flame.emission_energy_multiplier == flame_energy, "daylight modified story effects")
	city.set_daylight(false)
	verify(city.streetscape.lamp_glow.emission_energy_multiplier > 1., "night bulb does not emit")
	print("STREETSCAPE: %d real lamps · %d real cafe sets · %d facade modules" % [city.streetscape.lamp_count,city.streetscape.cafe_count,city.streetscape.facade_sections])
	verify(city.portals.size() == 6, "traversal gates changed")
	print("CITY ART: %d frontage mesh instances · %d fronts · %d GLBs · 6 two-K maps" % [transforms, fronts, city.scans.size()])
	city.free()
	for msg in failures:
		push_error(msg)
	quit(0 if failures.is_empty() else 1)
