extends Node3D
## Lightweight cosmetic rubble and dust. No additional rigid bodies.
var rng := RandomNumberGenerator.new()
var fragments: Array[Node3D] = []
var dust: GPUParticles3D
var material := StandardMaterial3D.new()
var exposed_concrete := StandardMaterial3D.new()

func _ready() -> void:
	rng.seed = 2237
	material.albedo_color = Color(0.38, 0.39, 0.40)
	material.roughness = 1.0
	exposed_concrete.albedo_color = Color(0.60, 0.57, 0.52)
	exposed_concrete.roughness = 0.96
	dust = GPUParticles3D.new()
	dust.one_shot = true
	dust.amount = 42 if OS.has_feature("mobile") or OS.has_feature("ios") else 80
	dust.lifetime = 1.3
	dust.explosiveness = 1.0
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 1, 0)
	process.spread = 70.0
	process.initial_velocity_min = 1.0
	process.initial_velocity_max = 4.0
	process.gravity = Vector3(0, -4, 0)
	dust.process_material = process
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.07
	particle_mesh.height = 0.14
	dust.draw_pass_1 = particle_mesh
	add_child(dust)

func show_collapse() -> void:
	_clear_fragments()
	for i in 12:
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rng.randf_range(0.2, 0.7), rng.randf_range(0.15, 0.55), rng.randf_range(0.2, 0.7))
		piece.mesh = box
		piece.material_override = exposed_concrete if i % 4 == 0 else material
		piece.position = Vector3(rng.randf_range(-1.5, 1.5), -1.0 + rng.randf_range(-0.2, 0.3), rng.randf_range(-0.8, 0.8))
		piece.rotation = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		add_child(piece)
		fragments.append(piece)
	dust.restart()
	dust.emitting = true

func show_restored() -> void:
	_clear_fragments()
	dust.emitting = false

func _clear_fragments() -> void:
	for piece in fragments:
		if is_instance_valid(piece):
			piece.queue_free()
	fragments.clear()
