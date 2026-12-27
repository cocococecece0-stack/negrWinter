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

func _build() -> void:
	# Road, frost and painted markings share the district's pavement batch.
	var sidewalks := preload("res://native/morozov_instancing.gd").new()
	for side in [-1.,1.]:
		var body := StaticBody3D.new()
		body.position = Vector3(side*7.,-.08,0)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4,.18,42)
		col.shape = box
		body.add_child(col)
		add_child(body)
		sidewalks.box(materials.concrete,body.position,box.size)
	sidewalks.build(self)
	lighting = preload("res://native/morozov_lighting.gd").new()
	lighting.name = "Lighting"
	add_child(lighting)
	var cars := preload("res://native/morozov_parked_cars.gd").new()
	cars.name = "ParkedCars"
	add_child(cars)
