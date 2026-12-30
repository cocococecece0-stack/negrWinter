extends RefCounted
const DiskProfile = preload("res://native/release/profile.gd")
## Same explicit graphics choice as the campaign. Never change quality on an FPS estimate.
const Quality = preload("res://native/quality.gd")

static func mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("ios") or OS.get_cmdline_user_args().has("--touch")

static func selected() -> int:
	var fallback := Quality.SHARP if mobile() else Quality.ULTRA
	var config := ConfigFile.new()
	if DiskProfile.read(config)!=OK: return fallback
	var choice = config.get_value("graphics","quality",fallback)
	return choice if choice is int and choice in [0,1,2] else fallback

static func apply(scene: Node3D, environment_node: WorldEnvironment, sun: DirectionalLight3D) -> void:
	var env := environment_node.environment
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128 if mobile() else Sky.RADIANCE_SIZE_256
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var sky := ProceduralSkyMaterial.new()
	sky.sky_curve = .22
	sky.ground_curve = .13
	env.sky.sky_material = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	sun.light_color = Color(.77,.85,1.)
	sun.shadow_normal_bias = .85
	sun.shadow_bias = .045
	var mode := selected()
	var viewport := scene.get_viewport()
	var renderer := RenderingServer.get_current_rendering_method()
	var spec: Dictionary = Quality.new().preset(mode,mobile(),renderer)
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = spec.scale
	viewport.msaa_3d = spec.msaa
	sun.shadow_enabled = spec.shadow
	sun.directional_shadow_max_distance = spec.shadow_distance
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if mobile() or mode!=Quality.ULTRA else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = .24 if mobile() else .13
	sun.directional_shadow_fade_start = .8
	env.glow_enabled = spec.glow
	env.glow_intensity = .46
	env.glow_bloom = .035
	env.glow_hdr_threshold = 1.12
	env.ssr_enabled = spec.ssr and not mobile()
	env.ssao_enabled = spec.ssao and not mobile()
	env.ssao_radius = 1.45
	env.ssao_intensity = 1.25
	env.ssr_max_steps = 48

# Reset every property owned here when crossing cities. The weather and chapter
# own the base colours, which are already set before these accents are applied.
static func atmosphere(city, mode: int):
	var env: Environment = city.scene.weather_environment.environment
	var sun: DirectionalLight3D = city.scene.weather_sun
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var kind := 3 if city.night_city else 2 if city.xinhai else 1 if city.aurelia else 0
	# The first frame after loading a static preset must see the entire
	# prefiltered reflection map. Keep incremental updates on real GPUs.
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if "llvmpipe" in adapter or "softpipe" in adapter or "swiftshader" in adapter:
		var filter_mode := Sky.PROCESS_MODE_QUALITY if kind<2 else Sky.PROCESS_MODE_INCREMENTAL
		if env.sky.process_mode!=filter_mode: env.sky.process_mode = filter_mode
	var angle := Vector3(-23,-32,0)
	var tint := Color("ffdbb3")
	var exposure := 1.02
	var scatter := .19
	var frost := 0.
	var dark := false
	# Sky cover is additive in ProceduralSkyMaterial. Keep the gradient
	# as horizon scatter and let the photographed layer carry the zenith.
	# Keep the overcast highlight roll-off and depth fog local to Morozov.
	# The other campaigns own their own sky curves and exponential haze.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if kind==0 else Environment.TONE_MAPPER_FILMIC
	env.fog_mode = Environment.FOG_MODE_DEPTH if kind==0 else Environment.FOG_MODE_EXPONENTIAL
	if sky.sky_cover!=null and kind!=0:
		env.fog_depth_begin = 10.
		env.fog_depth_end = 100.
		env.fog_depth_curve = 1.
		sky.sky_cover = null
		sky.sky_cover_modulate = Color.WHITE
		sun.shadow_normal_bias = .85
		sun.shadow_bias = .045
		sun.shadow_blur = 1.
		sun.light_specular = 1.
		env.fog_sky_affect = 1.
		env.fog_light_energy = 1.
		env.glow_intensity = .46
		env.glow_bloom = .035
		env.ssao_radius = 1.45
		env.ssao_intensity = 1.25
	if kind==0:
		if sky.sky_cover==null:
			sky.sky_cover = preload("res://native/morozov_surface_detail.gd").vram_plate("res://assets/morozov_winter/overcast.png")
		sky.sky_cover_modulate = [Color("bfcedd"),Color("303b50"),Color("abb6bf")][mode]
		sky.sky_top_color = [Color("435569"),Color("090e17"),Color("637483")][mode]
		sky.sky_horizon_color = [Color("8998aa"),Color("283244"),Color("9eabb6")][mode]
		env.fog_light_color = [Color("b8c3d0"),Color("354360"),Color("b5c0cb")][mode]
		env.tonemap_agx_white = 12.8
		env.fog_depth_begin = [29.,25.,20.][mode]
		env.fog_depth_end = [595.,476.,128.][mode]
		env.fog_depth_curve = [1.33,1.12,1.21][mode]
		env.fog_density = [.78,.89,.96][mode]
		env.fog_sky_affect = [.22,.14,.78][mode]
		env.fog_light_energy = [.71,.83,.97][mode]
		sun.light_specular = .43 if mode==0 else 1.
		sun.shadow_normal_bias = .325
		sun.shadow_bias = .019
		sun.shadow_blur = 1.28 if mode!=2 else 1.52
		env.ssao_radius = .82
		env.ssao_intensity = 2.15
		env.glow_bloom = .008
		env.glow_intensity = .31
		frost = [.36,.53,.94][mode]
		dark = mode==1
		if mode==0:
			angle = Vector3(-28,-41,0)
			tint = Color("fff3e5")
			sun.light_energy = .91
			exposure = 1.13
			env.ambient_light_color = Color("bfcedd")
			env.ambient_light_energy = .342
			scatter = .052
		if dark:
			angle = Vector3(-42,37,0)
			tint = Color("b6c8e3")
			sun.light_energy = .185
			env.ambient_light_color = Color("53617a")
			env.ambient_light_energy = .382
			exposure = 1.08
			scatter = .06
		elif mode==2:
			angle = Vector3(-52,-28,0)
			tint = Color("cfe2f5")
			exposure = .97
			env.ambient_light_energy = .54
			scatter = .035
		var lamps = city.scene.get_node("WinterStreet")
		lamps.materials.ice.roughness = .23 if mode==2 else .135
		lamps.materials.snow.roughness = .93 if mode==2 else .81
		city.scene.facades.lit_glass.emission_energy_multiplier = [.85,1.23,.98][mode]
	elif kind==1:
		dark = city.chapter.night
		var wet: bool = city.chapter.raining
		angle = Vector3(-36,52,0) if dark else Vector3(-18,-57,0)
		tint = Color("a1beeb") if dark else (Color("c5d4e3") if wet else Color("ffcd94"))
		exposure = 1.06 if dark else (.96 if wet else .88)
		scatter = .04 if wet or dark else .29
	elif kind==2:
		angle = Vector3(-26,58,0)
		tint = Color("ffdea9")
		sky.sky_top_color = Color("17416a")
		sky.sky_horizon_color = Color("e4a672")
		sky.sun_angle_max = 3.2
		env.fog_light_color = Color("6e91aa")
		env.fog_density = .0032
		env.ambient_light_color = Color("a2b5ca")
		env.ambient_light_energy = .62
		# The compatibility path clips the sunlit promenade much earlier.
		sun.light_energy = .63 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.16
		scatter = .045
		exposure = .94
		city.canal.water.set_shader_parameter("horizon",sky.sky_horizon_color)
		city.canal.water.set_shader_parameter("zenith",sky.sky_top_color)
	else:
		dark = true
		angle = Vector3(-31,24,0)
		tint = Color("b3c3ff")
		sky.sky_top_color = Color("090821")
		sky.sky_horizon_color = Color("635285")
		env.fog_light_color = Color("493e6b")
		env.fog_density = .009
		env.ambient_light_color = Color("948dbe")
		env.ambient_light_energy = .55
		sun.light_energy = .58
		scatter = .08
		exposure = 1.14
	sun.rotation_degrees = angle
	sun.light_color = tint
	env.fog_sun_scatter = scatter
	env.tonemap_exposure = exposure
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.sky_top_color.darkened(.42)
	for material in [city.tower_material,city.masonry]:
		material.set_shader_parameter("after_dark",dark)
		material.set_shader_parameter("horizon",sky.sky_horizon_color)
		material.set_shader_parameter("zenith",sky.sky_top_color)
		material.set_shader_parameter("canal_city",kind==2)
		material.set_shader_parameter("frost",frost)
	if kind==0:
		preload("res://native/morozov_courtyard.gd").finish(city.scene,mode)
		var dressing = city.scene.get_node_or_null("StreetDressing")
		if dressing and dressing.foliage: dressing.foliage.set_shader_parameter("load_snow",frost)
		if dressing and dressing.has_node("Kerbstones"):
			dressing.get_node("Kerbstones").material_override.set_shader_parameter("frost",frost)
	var fleet = city.scene.get_node_or_null("WinterStreet/ParkedCars")
	if fleet: fleet.set_winter(kind==0,mode)
	preload("res://native/morozov_surface_detail.gd").city_ground(city,kind==0,frost)
	city.basic.set_shader_parameter("winter_night",kind==0 and dark)
	city.basic.set_shader_parameter("frost",frost)
	city.basic.set_shader_parameter("obsidian",kind==3)
	city.basic.set_shader_parameter("canal",kind==2)
	city.basic.set_shader_parameter("rain_wetness",1. if kind==1 and city.chapter.raining else 0.)
	city.basic.set_shader_parameter("boulevard_night",kind==1 and dark)
