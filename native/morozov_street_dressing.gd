extends Node3D
## Repeatable street dressing with batched meshes: mobile-friendly visual density.
var batch_count := 0

func _ready() -> void:
	var snow := _mat(Color(0.78, 0.86, 0.93), 0.94)
	var metal := _mat(Color(0.20, 0.25, 0.30), 0.47)
	var bark := _mat(Color(0.19, 0.16, 0.15), 0.96)
	var needles := _mat(Color(0.10, 0.23, 0.22), 0.91)
	var concrete := _mat(Color(0.39, 0.42, 0.45), 0.92)
	var ice := _mat(Color(0.56, 0.69, 0.76), 0.19)
	# One MultiMesh draw per material and primitive type, no per-prop scripts.
	_batch_boxes(_snow_drifts(), snow, Vector3.ONE)
	_batch_boxes(_curbs(), concrete, Vector3.ONE)
	_batch_boxes(_bollards(), metal, Vector3.ONE)
	_batch_boxes(_icy_edges(), ice, Vector3.ONE)
	_batch_cylinders(_tree_trunks(), bark, 0.13, 2.3)
	_batch_cones(_tree_canopies(), needles, 1.2, 3.1)
	_batch_cones(_snowy_tree_tips(), snow, 0.63, 1.0)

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
			items.append(_transform(Vector3(side * 9.8, 0.12, z), Vector3(width, 0.12, 0.9)))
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
		items.append(_transform(Vector3(-4.62, -0.082, z), Vector3(0.48, 0.015, 1.2)))
		items.append(_transform(Vector3(4.62, -0.082, z + 0.5), Vector3(0.36, 0.015, 0.8)))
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
