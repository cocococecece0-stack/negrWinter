extends Node3D
## Repeatable street dressing with batched meshes: mobile-friendly visual density.
var batch_count := 0
var real_tree_assets := false
var tree_count := 0
const TREE_PATH := "res://assets/environment/"

func _ready() -> void:
	var snow: Material = get_parent().get_node("WinterStreet").materials.snow
	var metal := _mat(Color(0.20, 0.25, 0.30), 0.47)
	var bark := _mat(Color(0.19, 0.16, 0.15), 0.96)
	var needles := _mat(Color(0.10, 0.23, 0.22), 0.91)
	var concrete := _mat(Color(0.39, 0.42, 0.45), 0.92)
	var ice: Material = get_parent().get_node("WinterStreet").materials.ice
	# One MultiMesh draw per material and primitive type, no per-prop scripts.
	var drift := SphereMesh.new()
	drift.radius = .5
	drift.height = 1.0
	drift.radial_segments = 9
	drift.rings = 4
	_add_batch(drift, snow, _snow_drifts())
	_batch_boxes(_curbs(), concrete, Vector3.ONE)
	_batch_boxes(_bollards(), metal, Vector3.ONE)
	_add_batch(drift,ice,_icy_edges())
	if not _real_firs():
		_batch_cylinders(_tree_trunks(), bark, 0.13, 2.3)
		_batch_cones(_tree_canopies(), needles, 1.2, 3.1)
		_batch_cones(_snowy_tree_tips(), snow, 0.63, 1.0)
		tree_count = 16

func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _add_batch(mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	batch_count += 1

func _batch_boxes(items: Array[Transform3D], material: Material, _unused: Vector3) -> void:
	_add_batch(BoxMesh.new(), material, items)

func _batch_cylinders(items: Array[Transform3D], material: Material, radius: float, height: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.75
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	_add_batch(mesh, material, items)

func _batch_cones(items: Array[Transform3D], material: Material, radius: float, height: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	_add_batch(mesh, material, items)

func _transform(pos: Vector3, scale: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(scale), pos)

func _snow_drifts() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 20:
			var z := -19.0 + i * 2.0
			var width := 0.42 + float((i * 7) % 6) * 0.12
			items.append(_transform(Vector3(side*9.2,.015,z),Vector3(1.6+width,.4+width*.4,3.25)))
			items.append(_transform(Vector3(side*4.95,-.06,z+.33),Vector3(width*1.4,width*.37,2.9)))
	return items

func _curbs() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 20:
			items.append(_transform(Vector3(side * 5.08, -0.04, -19.0 + i * 2.0), Vector3(0.18, 0.17, 1.95)))
	return items

func _bollards() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 12:
			items.append(_transform(Vector3(side * 6.1, 0.36, -18.0 + i * 3.3), Vector3(0.13, 0.72, 0.13)))
	return items

func _icy_edges() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for i in 17:
		var z := -18.0 + i * 2.3
		items.append(_transform(Vector3(-4.62, -0.082, z), Vector3(0.87, 0.017, 1.95)))
		items.append(_transform(Vector3(4.62, -0.082, z + 0.5), Vector3(1.12, 0.017, 1.34)))
	return items

func _tree_trunks() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 8:
			items.append(_transform(Vector3(side * 12.4, 1.2, -17.5 + i * 5.0), Vector3.ONE))
	return items

func _tree_canopies() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 8:
			items.append(_transform(Vector3(side * 12.4, 3.3, -17.5 + i * 5.0), Vector3.ONE))
	return items

func _snowy_tree_tips() -> Array[Transform3D]:
	var items: Array[Transform3D] = []
	for side in [-1, 1]:
		for i in 8:
			items.append(_transform(Vector3(side * 12.4, 4.65, -17.5 + i * 5.0), Vector3.ONE))
	return items


# Use the existing game's two original fir models, photographic twig cards,
# and bark materials. Unlike the old cones, the silhouette has actual branches.
func _real_firs() -> bool:
	var bark_path := TREE_PATH + "bark.jpg"
	var normal_path := TREE_PATH + "bark_normal.jpg"
	var foliage_path := TREE_PATH + "fir_foliage.png"
	if not ResourceLoader.exists(bark_path) or not ResourceLoader.exists(normal_path) or not ResourceLoader.exists(foliage_path):
		return false
	var bark := _mat(Color(0.82, 0.87, 0.9), 0.94)
	bark.albedo_texture = load(bark_path)
	bark.normal_enabled = true
	bark.normal_texture = load(normal_path)
	bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var foliage := ShaderMaterial.new()
	foliage.shader = preload("res://native/morozov_fir.gdshader")
	foliage.set_shader_parameter("needles", load(foliage_path))
	var meshes := {}
	for variant in 2:
		for level in ["near", "far"]:
			var key := "%d_%s" % [variant, level]
			var path := TREE_PATH + "silver_fir_" + key + ".glb"
			if not ResourceLoader.exists(path):
				return false
			var scene := load(path) as PackedScene
			var tree := scene.instantiate()
			var part := tree as MeshInstance3D
			if part == null:
				var children := tree.find_children("*", "MeshInstance3D", true, false)
				if not children.is_empty():
					part = children[0] as MeshInstance3D
			if part == null or part.mesh == null or part.mesh.get_surface_count() < 2:
				tree.free()
				return false
			var mesh := part.mesh.duplicate() as Mesh
			mesh.surface_set_material(0, bark)
			mesh.surface_set_material(1, foliage)
			meshes[key] = mesh
			tree.free()
	# Batch each side and variant separately. Near/far ranges are evaluated
	# at the batch center; four small cells keep the transition predictable.
	for side in [-1, 1]:
		for cell in 2:
			for variant in 2:
				var transforms: Array[Transform3D] = []
				for j in 2:
					var i := cell * 4 + j * 2 + variant
					var scale_value := .47 + float((i * 7 + side + 4) % 5) * .035
					var yaw := float(i * 3 + side) * .89
					var pos := Vector3(side * (9.95 if i in [2,3,4,5] else 12.4), -.12, -17.5 + i * 5.0)
					transforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * scale_value), pos))
					tree_count += 1
				for level in ["near", "far"]:
					var key := "%d_%s" % [variant, level]
					_add_batch(meshes[key], null, transforms)
					var batch := get_child(get_child_count() - 1) as MultiMeshInstance3D
					batch.name = "Fir_%d_%d_%s" % [side, cell, key]
					batch.visibility_range_begin = 0.0 if level == "near" else 27.0
					batch.visibility_range_end = 27.0 if level == "near" else 95.0
	real_tree_assets = true
	return true
