extends Node3D
## Visit-local presets. The common weather controller still owns city changes.
const NAMES := ["Закат","Ночь","День","Дождь"]
var mode := 0
var city
var rain: GPUParticles3D
var streaks: ShaderMaterial
var last_boats := Vector4.INF

func setup(manager):
	city = manager
	city.scene.get_node("Weather").weather_changed.connect(_on_weather)

func _exit_tree():
	if not is_instance_valid(city) or not is_instance_valid(city.scene): return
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
		env.fog_density = .0021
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
		env.fog_density = .0024 if night else (.0042 if wet else .00165)
		env.ambient_light_color = Color("657fa3") if night else Color("afc2d6")
		env.ambient_light_energy = .33 if night else (.66 if wet else .64)
		env.tonemap_exposure = 1.02 if night else .91
		sun.light_color = Color("91b3dc") if night else (Color("bbd4df") if wet else Color("fff0d8"))
		sun.rotation_degrees = Vector3(-38,-34,0) if night else Vector3(-48,32,0)
		sun.light_energy = (.17 if night else (.62 if wet else 1.67))*(.64 if gl else 1.)
		sky.sun_angle_max = 1.46 if night else (13. if wet else 3.1)
	var distance_mat: ShaderMaterial = city.canal.roofs.blocks.distance_mat
	var trim: ShaderMaterial = city.line.view.trim
	trim.set_shader_parameter("night",night)
	trim.set_shader_parameter("rain",1. if wet else 0.)
	var lens: StandardMaterial3D = city.canal.roofs.quay.lens
	if lens: lens.emission_energy_multiplier = 2.45 if night else (.78 if wet else .41)
	for material in [city.tower_material,city.canal.water,distance_mat,trim]:
		material.set_shader_parameter("horizon",sky.sky_horizon_color)
		material.set_shader_parameter("zenith",sky.sky_top_color)
	for material in [city.canal.water,distance_mat]:
		material.set_shader_parameter("night",night)
	city.line.view.paving.set_shader_parameter("night",night)
	city.line.view.paving.set_shader_parameter("rain",1. if wet else 0.)
	city.tower_material.set_shader_parameter("after_dark",night)
	city.basic.set_shader_parameter("rain_wetness",1. if wet else 0.)
	city.canal.water.set_shader_parameter("rain",1. if wet else 0.)
	if wet and not rain: _shower()
	if rain:
		rain.visible = wet
		rain.emitting = wet
		if wet: rain.restart()

func _process(_dt: float):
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
