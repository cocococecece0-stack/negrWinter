extends RefCounted
## Reusable structural kit. A module is a set of collidable wall strips,
## not a single filled cube. This leaves actual door/window openings.
static func add_piece(parent: StaticBody3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.position = pos
	mesh.material_override = mat
	parent.add_child(mesh)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = pos
	parent.add_child(collider)

static func build_module(body: StaticBody3D, mat: Material, ground_floor: bool, center: bool) -> void:
	# Outer shell: solid columns, lintels and floor plate. The middle is open.
	add_piece(body, Vector3(-1.65, 0, 0), Vector3(0.30, 2.70, 2.2), mat)
	add_piece(body, Vector3(1.65, 0, 0), Vector3(0.30, 2.70, 2.2), mat)
	add_piece(body, Vector3(0, 1.22, 0), Vector3(3.6, 0.25, 2.2), mat)
	add_piece(body, Vector3(0, -1.28, 0), Vector3(3.6, 0.20, 2.2), mat)
	# Rear wall: broad window opening. The central ground-floor bay
	# has a full-height doorway to the staircase.
	if ground_floor and center:
		add_piece(body, Vector3(-1.26, 0, 1.02), Vector3(1.08, 2.7, 0.16), mat)
		add_piece(body, Vector3(1.26, 0, 1.02), Vector3(1.08, 2.7, 0.16), mat)
		add_piece(body, Vector3(0, 1.08, 1.02), Vector3(1.45, 0.54, 0.16), mat)
	else:
		add_piece(body, Vector3(-1.38, 0, 1.02), Vector3(0.85, 2.7, 0.16), mat)
		add_piece(body, Vector3(1.38, 0, 1.02), Vector3(0.85, 2.7, 0.16), mat)
		add_piece(body, Vector3(0, 1.03, 1.02), Vector3(1.9, 0.64, 0.16), mat)
		add_piece(body, Vector3(0, -0.95, 1.02), Vector3(1.9, 0.7, 0.16), mat)
	# Front wall: central entrance on ground floor; window elsewhere.
	if ground_floor and center:
		add_piece(body, Vector3(-1.25, 0, -1.02), Vector3(1.1, 2.7, 0.16), mat)
		add_piece(body, Vector3(1.25, 0, -1.02), Vector3(1.1, 2.7, 0.16), mat)
		add_piece(body, Vector3(0, 1.08, -1.02), Vector3(1.4, 0.54, 0.16), mat)
	else:
		add_piece(body, Vector3(-1.38, 0, -1.02), Vector3(0.85, 2.7, 0.16), mat)
		add_piece(body, Vector3(1.38, 0, -1.02), Vector3(0.85, 2.7, 0.16), mat)
		add_piece(body, Vector3(0, 1.03, -1.02), Vector3(1.9, 0.64, 0.16), mat)
		add_piece(body, Vector3(0, -0.95, -1.02), Vector3(1.9, 0.7, 0.16), mat)
