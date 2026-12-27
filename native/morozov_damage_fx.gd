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
	dust.emitting = false
	# Idle emitters can still submit their full capacity to both sun cascades.
	# Keep shadows on the actual debris and draw the dust only during its burst.
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.hide()
	dust.finished.connect(dust.hide)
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
	particle_mesh.radial_segments = 6
	particle_mesh.rings = 2
	particle_mesh.material = material
	particle_mesh.radius = 0.07
	particle_mesh.height = 0.14
	dust.draw_pass_1 = particle_mesh
	add_child(dust)

func show_collapse() -> void:
	_clear_fragments()
	for i in 12:
		var piece := MeshInstance3D.new()
		var box := PrismMesh.new()
		box.left_to_right = rng.randf_range(.14,.86)
		box.size = Vector3(rng.randf_range(0.2, 0.7), rng.randf_range(0.15, 0.55), rng.randf_range(0.2, 0.7))
		piece.mesh = box
		piece.material_override = exposed_concrete if i % 4 == 0 else material
		piece.position = Vector3(rng.randf_range(-1.5, 1.5), -1.0 + rng.randf_range(-0.2, 0.3), rng.randf_range(-0.8, 0.8))
		piece.rotation = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		add_child(piece)
		fragments.append(piece)
		var drop := maxf(.0, piece.global_position.y - .09)
		var duration := maxf(.18, sqrt(2.0 * drop / 9.81))
		var destination := piece.position + Vector3(rng.randf_range(-.55,.55), -drop, rng.randf_range(-.9,.9))
		var tween := piece.create_tween().set_parallel()
		tween.tween_property(piece,"position",destination,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(piece,"rotation",piece.rotation+Vector3(1.7,.8,2.2),duration)
	dust.show()
	dust.restart()
	dust.emitting = true

func show_restored() -> void:
	_clear_fragments()
	dust.emitting = false
	dust.hide()

func _clear_fragments() -> void:
	for piece in fragments:
		if is_instance_valid(piece):
			piece.queue_free()
	fragments.clear()

