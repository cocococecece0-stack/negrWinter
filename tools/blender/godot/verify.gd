extends SceneTree
func _initialize() -> void:
	call_deferred("_run")

func stats(node: Node, data: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh:
		data.meshes += 1
		for surface in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			data.triangles += int((indices.size() if not indices.is_empty() else vertices.size()) / 3)
			if node.mesh.surface_get_material(surface) != null:
				data.materials += 1
	if node is Skeleton3D:
		data.bones += node.get_bone_count()
	if node is AnimationPlayer:
		data.animations += node.get_animation_list().size()
	if node is CollisionShape3D and node.shape:
		data.collisions += 1
	for child in node.get_children():
		stats(child, data)

func _run() -> void:
	var measurements := {}
	for profile in ["mobile", "pc", "mobile_far"]:
		var packed = load("res://" + profile + ".glb")
		if not packed is PackedScene:
			push_error("GLB import failed " + profile)
			quit(1)
			return
		var asset = packed.instantiate()
		root.add_child(asset)
		await process_frame
		var data := {"meshes":0, "triangles":0, "materials":0, "bones":0, "animations":0, "collisions":0}
		stats(asset,data)
		print("GODOT_IMPORT ", profile, " ", JSON.stringify(data))
		if data.meshes < 8 or data.triangles <= 0 or data.materials < 5 or data.bones < 1 or data.animations < 1 or data.collisions < 1:
			push_error("Missing expected mesh/material/rig/animation/collision " + profile)
			quit(2)
			return
		measurements[profile] = data.triangles
		asset.free()
	if measurements.mobile >= measurements.pc or measurements.mobile_far >= measurements.mobile:
		push_error("LOD triangle ordering invalid")
		quit(3)
		return
	print("GODOT_ASSET_RUNTIME_PASS ", JSON.stringify(measurements))
	quit(0)
