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
	verify(transforms >= 1200, "missing façade mesh detail")
	verify(city.portals.size() == 6, "traversal gates changed")
	print("CITY ART: %d frontage mesh instances · %d fronts · %d GLBs · 6 two-K maps" % [transforms, fronts, city.scans.size()])
	city.free()
	for msg in failures:
		push_error(msg)
	quit(0 if failures.is_empty() else 1)
