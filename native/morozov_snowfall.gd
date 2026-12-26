extends Node3D
## Camera-following snowfall volume with low-cost GPU particles.
@export var snow_amount := 300
@export var snowfall_radius := 18.0
var particles: GPUParticles3D
var follow_target: Node3D

func _ready() -> void:
	particles = GPUParticles3D.new()
	particles.amount = mini(snow_amount, 190) if OS.has_feature("mobile") or OS.has_feature("ios") else snow_amount
	particles.lifetime = 7.0
	particles.explosiveness = 0.0
	particles.visibility_aabb = AABB(Vector3(-25, -20, -25), Vector3(50, 45, 50))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(snowfall_radius, 8.0, snowfall_radius)
	process.direction = Vector3(0.2, -1.0, 0.1)
	process.spread = 12.0
	process.initial_velocity_min = 1.8
	process.initial_velocity_max = 3.0
	process.gravity = Vector3(0.1, -0.8, 0.05)
	particles.process_material = process
	var flake := QuadMesh.new()
	flake.size = Vector2(0.06, 0.06)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.89, 0.93, 1.0, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	flake.material = mat
	particles.draw_pass_1 = flake
	add_child(particles)
	particles.emitting = true

func _process(_delta: float) -> void:
	if is_instance_valid(follow_target):
		global_position = follow_target.global_position + Vector3(0, 8, 0)
