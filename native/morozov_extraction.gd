extends Node3D
## Diegetic extraction beacon. The mission marker points here at stage 3.
var light: OmniLight3D
var ring: MeshInstance3D
var time := 0.0

func _ready() -> void:
	position = Vector3(0, 0.12, 19)
	# Leave the tyre tracks visible through the extraction marker. This
	# is the old visual radius, independent of the mission's proximity test.
	var hoop := TorusMesh.new()
	hoop.inner_radius = 1.525
	hoop.outer_radius = 1.6
	hoop.rings = 64
	hoop.ring_segments = 6
	ring = MeshInstance3D.new()
	ring.mesh = hoop
	ring.scale.y = .32
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.30, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.65, 0.9)
	mat.emission_energy_multiplier = 1.05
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
