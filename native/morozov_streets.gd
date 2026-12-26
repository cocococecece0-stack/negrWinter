extends Node3D
## Lightweight winter street blockout: sidewalks, parked cars, lamps, snowbanks.
var materials: Dictionary = {}

func _ready() -> void:
	_make_material("asphalt", Color(0.17, 0.20, 0.23))
	_make_material("snow", Color(0.81, 0.86, 0.89))
	_make_material("concrete", Color(0.44, 0.47, 0.49))
	_make_material("metal", Color(0.23, 0.28, 0.31))
	_make_material("car", Color(0.34, 0.40, 0.44))
	_make_material("ice", Color(0.53, 0.63, 0.70))
	materials["ice"].roughness = 0.16
	materials["ice"].metallic = 0.22
	_build()

func _make_material(key: String, tint: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.26 if key == "asphalt" else 0.85
	mat.metallic = 0.18 if key == "asphalt" else 0.0
	if key in ["asphalt", "snow", "concrete"]:
		preload("res://native/morozov_surface_detail.gd").apply(mat, key)
	materials[key] = mat

func _block(pos: Vector3, size: Vector3, material: String, collision := false) -> Node3D:
	var root := StaticBody3D.new()
	root.position = pos
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = materials[material]
	root.add_child(mesh)
	if collision:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		col.shape = box
		root.add_child(col)
	add_child(root)
	return root

func _build() -> void:
	_block(Vector3(0, -0.15, 0), Vector3(10, 0.12, 42), "asphalt")
	for side in [-1, 1]:
		_block(Vector3(side * 7, -0.08, 0), Vector3(4, 0.18, 42), "concrete", true)
		for index in 7:
			var z := -18.0 + index * 6.0
			_block(Vector3(side * 9.0, 0.15, z), Vector3(1.5, 0.45, 1.6), "snow")
			_block(Vector3(side * 8.8, 2.2, z), Vector3(0.13, 4.4, 0.13), "metal")
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(side * 8.8, 4.2, z)
			lamp.light_energy = 0.45
			lamp.omni_range = 6
			lamp.light_color = Color(1.0, 0.84, 0.63)
			add_child(lamp)
	for index in 5:
		var z := -16.0 + index * 8.0
		var x := -3.0 if index % 2 == 0 else 3.0
		_block(Vector3(x, 0.45, z), Vector3(1.8, 0.8, 3.5), "car", true)
		_block(Vector3(x, 1.05, z), Vector3(1.5, 0.6, 1.9), "metal")
	for index in 8:
		var z_ice := -17.0 + index * 4.7
		var x_ice := -1.8 if index % 2 == 0 else 1.5
		_block(Vector3(x_ice, -0.083, z_ice), Vector3(1.35, 0.015, 2.2), "ice")
	for index in 12:
		_block(Vector3(0, -0.075, -19 + index * 3.5), Vector3(0.15, 0.01, 1.6), "snow")
