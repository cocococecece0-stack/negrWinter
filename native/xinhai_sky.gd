extends Node3D
## Visit-local presets. The common weather controller still owns city changes.
const NAMES := ["Закат","Ночь","День","Дождь"]
var mode := 0
var city
var rain: GPUParticles3D
var streaks: ShaderMaterial
var last_boats := Vector4.INF
var clouds: Texture2D
var capture: ReflectionProbe
var last_site := -1
var previous := {}

const ENV_KEYS := ["tonemap_mode","tonemap_agx_white","fog_mode","fog_density","fog_depth_begin",
	"fog_depth_end","fog_depth_curve","glow_intensity","glow_bloom","fog_sky_affect"]
const SUN_KEYS := ["shadow_bias","shadow_normal_bias","shadow_blur"]

func _local_light(env: Environment, sun: DirectionalLight3D, sky: ProceduralSkyMaterial):
	# Neutral CC0 cloud luminance is shared. The city controls its own tint.
	if not clouds:
		clouds = preload("res://native/morozov_surface_detail.gd").vram_plate("res://assets/morozov_winter/overcast.png")
	sky.sky_cover = clouds
	sky.sky_cover_modulate = [Color("ffd0a479"),Color("45577a8a"),Color("aac2d662"),Color("b4c9d9cb")][mode]
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 12.1
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 25. if mode!=3 else 21.
	env.fog_depth_end = [474.,395.,542.,310.][mode]
	# Godot resets density to 1 when switching to depth fog. It is now
	# opacity at the far end, independent of the exponential coefficient.
	env.fog_density = [.53,.63,.46,.72][mode]
	env.fog_depth_curve = 1.39
	env.fog_sky_affect = .65
	env.glow_intensity = .31 if mode==1 else .205
	env.glow_bloom = .008
	sun.shadow_normal_bias = .57
	sun.shadow_bias = .028
	sun.shadow_blur = 1.12
	if mode==0:
		sun.rotation_degrees = Vector3(-19,62,0)
		sun.light_color = Color("ffc58d")
	if mode==1:
		env.ambient_light_energy = .284
	last_site = -1

func _area():
	var location := 2 if city.center==Vector2i(120,3) else 1 if city.center==Vector2i(120,-3) else 0
	if location==last_site: return
	last_site = location
	if mode in [2,3]:
		var scene = city.scene
		scene.weather_sun.light_color = Color("c8d6e6") if location==2 else Color("bbd4df" if mode==3 else "fff0d8")
	# Only Ultra Forward+ captures a local environment. The opaque scene
	# and sky passes remain the only reflection inputs on the mobile path.
	if not capture: return
	capture.visible = location!=1
	if capture.visible:
		capture.position = Vector3(-20,2.7,300) if location==2 else Vector3(-26,2.65,-20.5)
		capture.size = Vector3(30,6,19) if location==2 else Vector3(28,6,10)
		capture.update_mode = ReflectionProbe.UPDATE_ONCE


# The first ReflectionProbe reserves the entire scenario atlas, even for
# a single box. Do not resize the shared project atlas from an individual city.
static func atlas_fits(size: int, count: int) -> bool:
	# RGBA16F, six cube faces, mip chain. Excludes temporary filter targets.
	return size>0 and count>0 and size*size*count*6*8*4 <= 64*1024*1024*3

static func local_probe_allowed() -> bool:
	var path := "rendering/reflections/reflection_atlas/"
	return atlas_fits(ProjectSettings.get_setting_with_override(path+"reflection_size"),
		ProjectSettings.get_setting_with_override(path+"reflection_count"))

func setup(manager):
	city = manager
	var env: Environment = city.scene.weather_environment.environment
	for key in ENV_KEYS: previous[key] = env.get(key)
	for key in SUN_KEYS: previous[key] = city.scene.weather_sun.get(key)
	if not city.Visual.mobile() and city.Visual.selected()==preload("res://native/quality.gd").ULTRA and RenderingServer.get_current_rendering_method()=="forward_plus" and local_probe_allowed():
		capture = ReflectionProbe.new()
		capture.box_projection = true
		capture.enable_shadows = false
		capture.intensity = .54
		capture.max_distance = 34.
		capture.visible = false
		add_child(capture)
	city.scene.get_node("Weather").weather_changed.connect(_on_weather)

func _exit_tree():
	if not is_instance_valid(city) or not is_instance_valid(city.scene): return
	if is_instance_valid(city.scene.weather_environment) and is_instance_valid(city.scene.weather_sun):
		var env: Environment = city.scene.weather_environment.environment
		for key in ENV_KEYS: env.set(key,previous[key])
		for key in SUN_KEYS: city.scene.weather_sun.set(key,previous[key])
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		if sky and sky.sky_cover==clouds:
			sky.sky_cover = null
			sky.sky_cover_modulate = Color.WHITE
	var weather = city.scene.get_node_or_null("Weather")
	if weather and weather.weather_changed.is_connected(_on_weather):
		weather.weather_changed.disconnect(_on_weather)
	city.basic.set_shader_parameter("rain_wetness",0.)
	city.canal.water.set_shader_parameter("rain",0.)
	city.canal.water.set_shader_parameter("night",false)

func select(index: int):
	mode = posmod(index,NAMES.size())
	city.scene.get_node("Weather").set_weather(1 if mode==1 else 0)

func _on_weather(preset: int):
	if not city.xinhai: return
	if preset==1: mode = 1
	elif mode==1: mode = 0
	var env: Environment = city.scene.weather_environment.environment
	var sun: DirectionalLight3D = city.scene.weather_sun
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var wet := mode==3
	var night := mode==1
	if mode==0:
		sky.sky_top_color = Color("455d82")
		sky.sky_horizon_color = Color("f9bf90")
		sky.ground_horizon_color = sky.sky_horizon_color
		sky.ground_bottom_color = Color("52404b")
		sky.sun_angle_max = 4.2
		env.fog_light_color = Color("d29879")
		env.ambient_light_color = Color("acc0db")
		env.ambient_light_energy = .55
		env.tonemap_exposure = .98
		sun.light_color = Color("ffbc85")
		sun.rotation_degrees = Vector3(-26,37,0)
		sun.light_energy = .93 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.43
	if mode!=0:
		var gl := RenderingServer.get_current_rendering_method()=="gl_compatibility"
		sky.sky_top_color = Color("050e20") if night else (Color("566c82") if wet else Color("346998"))
		sky.sky_horizon_color = Color("283950") if night else (Color("9dafb7") if wet else Color("c4d6de"))
		sky.ground_horizon_color = sky.sky_horizon_color
		sky.ground_bottom_color = sky.sky_top_color.darkened(.42)
		env.fog_light_color = Color("162541") if night else sky.sky_horizon_color
		env.ambient_light_color = Color("657fa3") if night else Color("afc2d6")
		env.ambient_light_energy = .33 if night else (.66 if wet else .64)
		env.tonemap_exposure = 1.02 if night else .91
		sun.light_color = Color("91b3dc") if night else (Color("bbd4df") if wet else Color("fff0d8"))
		sun.rotation_degrees = Vector3(-38,-34,0) if night else Vector3(-48,32,0)
		sun.light_energy = (.17 if night else (.62 if wet else 1.67))*(.64 if gl else 1.)
		sky.sun_angle_max = 1.46 if night else (13. if wet else 3.1)
	_local_light(env,sun,sky)
	publish(sky,true)
	var lens: StandardMaterial3D = city.canal.roofs.quay.lens
	if lens: lens.emission_energy_multiplier = 2.45 if night else (.78 if wet else .41)
	if wet and not rain: _shower()
	if rain:
		rain.visible = wet
		rain.emitting = wet
		if wet: rain.restart()

# Publish one sky sample synchronously, including at palette construction and
# every intermediate exposure. Never copy trim uniforms on a deferred signal.
func publish(sky: ProceduralSkyMaterial, preset_changed := false):
	var blocks = city.canal.roofs.blocks
	var palette = blocks.palette
	var horizon := sky.sky_horizon_color
	var zenith := sky.sky_top_color
	var night := mode==1
	var wet := float(mode==3)
	for mat: ShaderMaterial in [city.line.view.trim,city.canal.water,city.line.view.paving,
			blocks.distance_mat,city.tower_material,palette.walls if palette else null,
			palette.joinery if palette else null]:
		if not mat: continue
		mat.set_shader_parameter(&"horizon",horizon)
		mat.set_shader_parameter(&"zenith",zenith)
		if preset_changed:
			mat.set_shader_parameter(&"after_dark" if mat==city.tower_material else &"night",night)
			if mat!=city.tower_material: mat.set_shader_parameter(&"rain",wet)
	if preset_changed: city.basic.set_shader_parameter(&"rain_wetness",wet)

func _process(_dt: float):
	_area()
	# Water shares one material across cells. An unloaded ferry must not
	# leave a reflection at its last dock. Upload only on motion or stream.
	var positions := Vector4(90.,90.,90.,90.)
	if absi(city.center.y)<=2:
		for i in 4:
			var tile = city.tiles.get(Vector2i(119+i,0))
			if not tile: continue
			var hall = tile.get_node_or_null("Port")
			if hall: positions[i] = hall.boat.position.z
	if last_boats!=positions:
		last_boats = positions
		city.canal.water.set_shader_parameter("ferries",positions)
	if not rain or not rain.emitting: return
	rain.global_position = city.scene.player.global_position+Vector3.UP*7.
	# Only one ferry can intersect the emitter. Use its actual position
	# during calls and crossings. The train can move without the passenger.
	var port = city.canal.port(city)
	var boat: Vector3 = port.boat.global_position if port else Vector3.INF
	streaks.set_shader_parameter("boat",Vector2(boat.x,boat.z) if port else Vector2(-100.,0.))
	streaks.set_shader_parameter("train_z",city.line.car.position.z)

func _shower():
	rain = GPUParticles3D.new()
	rain.amount = 420 if city.Visual.mobile() else 900
	rain.lifetime = 1.1
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-20,-22,-20),Vector3(40,40,40))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(14,2,14)
	motion.direction = Vector3(.16,-1,.06)
	motion.spread = 4
	motion.initial_velocity_min = 12
	motion.initial_velocity_max = 18
	motion.gravity = Vector3(0,-4,0)
	rain.process_material = motion
	var streak := QuadMesh.new()
	streak.size = Vector2(.027,.213)
	streaks = ShaderMaterial.new()
	streaks.shader = preload("res://native/xinhai_rain.gdshader")
	streak.material = streaks
	rain.draw_pass_1 = streak
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	rain.global_position = city.scene.player.global_position+Vector3.UP*7.
