extends Node3D
## Winter street with shared sculpted vehicle meshes and PBR road surfaces.
var materials: Dictionary = {}
var lighting: Node3D

func _ready() -> void:
	_make_material("asphalt", Color(0.17, 0.20, 0.23))
	_make_material("snow", Color(0.81, 0.86, 0.89))
	_make_material("concrete", Color(0.44, 0.47, 0.49))
	_make_material("metal", Color(0.23, 0.28, 0.31))
	_make_material("car", Color(0.34, 0.40, 0.44))
	_make_material("ice", Color(0.53, 0.63, 0.70))
	materials["ice"].roughness = 0.16
	materials["ice"].metallic = 0.22
	var ice: StandardMaterial3D = materials["ice"]
	ice.normal_enabled = true
	ice.normal_texture = materials["snow"].normal_texture
	ice.normal_scale = .16
	ice.uv1_scale = Vector3(1.8,2.4,1.)
	ice.clearcoat_enabled = true
	ice.clearcoat = .55
	ice.clearcoat_roughness = .19
	var road: StandardMaterial3D = materials["asphalt"]
	road.roughness_texture = preload("res://assets/asphalt_02_rough_1k.jpg")
	road.roughness = .7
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
	lighting = preload("res://native/morozov_lighting.gd").new()
	lighting.name = "Lighting"
	add_child(lighting)
	var cars := preload("res://native/morozov_parked_cars.gd").new()
	cars.name = "ParkedCars"
	add_child(cars)
	for index in 8:
		var z_ice := -17.0 + index * 4.7
		var x_ice := -1.8 if index % 2 == 0 else 1.5
		_block(Vector3(x_ice, -0.083, z_ice), Vector3(1.35, 0.015, 2.2), "ice")
	for index in 12:
		_block(Vector3(0, -0.075, -19 + index * 3.5), Vector3(0.15, 0.01, 1.6), "snow")

