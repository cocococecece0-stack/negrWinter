extends Node3D
## In-world navigation beacons for the first Morozov mission.
var mission: Node
var marker: MeshInstance3D
var glow: OmniLight3D
var time := 0.0
const POINTS := [
	Vector3(0, 2.6, -7),
	Vector3(-5, 2.7, 12),
	Vector3(0, 4.5, -1.7),
	Vector3(0, 2.6, 19)
]

func configure(m: Node) -> void:
	mission = m
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.36
	mesh.height = 0.8
	marker = MeshInstance3D.new()
	marker.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.8, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.45, 0.8)
	mat.emission_energy_multiplier = 2.0
	marker.material_override = mat
	add_child(marker)
	glow = OmniLight3D.new()
	glow.light_color = Color(0.2, 0.65, 1.0)
	glow.light_energy = 0.7
	glow.omni_range = 3.0
	add_child(glow)

func _process(delta: float) -> void:
	if mission == null:
		return
	visible = not mission.completed
	if not visible:
		return
	time += delta
	var index: int = clampi(mission.stage, 0, POINTS.size() - 1)
	position = POINTS[index] + Vector3(0, sin(time * 2.0) * 0.2, 0)
	marker.rotation.y += delta
