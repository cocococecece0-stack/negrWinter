extends Node
## Visual-first mobile quality configuration for iPhone 11 Pro / A13.
## Never infer actual device FPS from desktop CI.
const MOBILE_SCALE := 0.85
const MOBILE_SHADOW_DISTANCE := 38.0

static func apply(scene: Node3D, environment_node: WorldEnvironment, sun: DirectionalLight3D) -> void:
	var mobile := OS.has_feature("mobile") or OS.has_feature("ios") or OS.get_cmdline_user_args().has("--touch")
	var env := environment_node.environment
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.12, 0.19, 0.30)
	sky.sky_horizon_color = Color(0.42, 0.52, 0.64)
	sky.ground_bottom_color = Color(0.16, 0.19, 0.24)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.sun_angle_max = 12.0
	env.sky.sky_material = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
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
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = MOBILE_SCALE

