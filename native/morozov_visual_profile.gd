extends Node
## Visual-first mobile quality configuration for iPhone 11 Pro / A13.
## Never infer actual device FPS from desktop CI.
const MOBILE_SCALE := 0.85
const MOBILE_SHADOW_DISTANCE := 38.0

static func apply(scene: Node3D, environment_node: WorldEnvironment, sun: DirectionalLight3D) -> void:
	var mobile := OS.has_feature("mobile") or OS.has_feature("ios")
	var env := environment_node.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.19, 0.25, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.47, 0.62)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.47, 0.56, 0.67)
	env.fog_density = 0.012
	sun.light_color = Color(0.77, 0.85, 1.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = MOBILE_SHADOW_DISTANCE if mobile else 65.0
	if mobile:
		# Keep materials and atmosphere; reduce pixel cost instead of disabling effects.
		var viewport := scene.get_viewport()
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		viewport.scaling_3d_scale = MOBILE_SCALE
