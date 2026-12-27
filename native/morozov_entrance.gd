extends Node3D
## Ground-floor entrance and interior corridor blockout with physical openings.
## Separate from the facade: walls use segmented pieces rather than solid panels.
var plaster := StandardMaterial3D.new()
var floor_mat := StandardMaterial3D.new()
var detail := preload("res://native/morozov_instancing.gd").new()

func _ready() -> void:
	plaster.albedo_color = Color(0.55, 0.55, 0.51)
	plaster.roughness = 0.94
	preload("res://native/morozov_surface_detail.gd").apply(plaster,"concrete")
	floor_mat.albedo_color = Color(0.29, 0.32, 0.34)
	_build()
	detail.build(self)

func _piece(position: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = position
	detail.box(mat,position,size)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _build() -> void:
	# Narrow entrance vestibule outside the main building.
	_piece(Vector3(0, -0.1, -4.2), Vector3(3.2, 0.2, 4.5), floor_mat)
	_piece(Vector3(-1.6, 1.5, -4.2), Vector3(0.18, 3, 4.5), plaster)
	_piece(Vector3(1.6, 1.5, -4.2), Vector3(0.18, 3, 4.5), plaster)
	_piece(Vector3(0, 2.85, -4.2), Vector3(3.2, 0.2, 4.5), plaster)
	# Door opening at z=-6.45: 1.6 m wide, 2.25 m high.
	_piece(Vector3(-1.2, 1.5, -6.45), Vector3(0.8, 3, 0.18), plaster)
	_piece(Vector3(1.2, 1.5, -6.45), Vector3(0.8, 3, 0.18), plaster)
	_piece(Vector3(0, 2.63, -6.45), Vector3(1.6, 0.74, 0.18), plaster)
	# A second opening toward the rear staircase.
	_piece(Vector3(-1.2, 1.5, -1.95), Vector3(0.8, 3, 0.18), plaster)
	_piece(Vector3(1.2, 1.5, -1.95), Vector3(0.8, 3, 0.18), plaster)
	_piece(Vector3(0, 2.63, -1.95), Vector3(1.6, 0.74, 0.18), plaster)
