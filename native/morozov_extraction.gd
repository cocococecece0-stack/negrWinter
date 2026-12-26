extends Node3D
## Diegetic extraction beacon. The mission marker points here at stage 3.
var light: OmniLight3D
var ring: MeshInstance3D
var time := 0.0

func _ready() -> void:
	position = Vector3(0, 0.12, 19)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.6
	cylinder.bottom_radius = 1.6
	cylinder.height = 0.06
	ring = MeshInstance3D.new()
	ring.mesh = cylinder
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.30, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.65, 0.9)
	mat.emission_energy_multiplier = 1.5
	ring.material_override = mat
	add_child(ring)
	light = OmniLight3D.new()
	light.position.y = 0.5
	light.omni_range = 5.0
	light.light_energy = 0.7
	light.light_color = Color(0.15, 0.8, 1.0)
	add_child(light)

func _process(delta: float) -> void:
	time += delta
	light.light_energy = 0.5 + 0.2 * sin(time * 2.0)
