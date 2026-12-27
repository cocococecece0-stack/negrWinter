extends Node
## Three authored atmosphere presets; no expensive volumetric fog on mobile.
signal weather_changed(mode: int)
var environment: Environment
var sun: DirectionalLight3D
var snowfall: Node3D
var mode := 0
const NAMES := ["Blue hour", "Night", "Blizzard"]

func configure(env: Environment, light: DirectionalLight3D, snow: Node3D) -> void:
	environment = env
	sun = light
	snowfall = snow
	set_weather(0)

func set_weather(index: int) -> void:
	mode = posmod(index, NAMES.size())
	match mode:
		0:
			_apply(Color(0.19, 0.25, 0.34), Color(0.38, 0.47, 0.62), Color(0.47, 0.56, 0.67), 0.012, 1.35, 0.65, 0.7)
		1:
			_apply(Color(0.025, 0.04, 0.085), Color(0.19, 0.26, 0.43), Color(0.13, 0.19, 0.31), 0.016, 0.23, 0.48, 0.45)
		2:
			_apply(Color(0.43, 0.49, 0.56), Color(0.60, 0.65, 0.72), Color(0.65, 0.70, 0.77), 0.065, 0.42, 0.85, 1.0)

	weather_changed.emit(mode)

func _apply(sky: Color, ambient: Color, fog: Color, density: float, energy: float, ambient_energy: float, snow_ratio: float) -> void:
	environment.background_color = sky
	if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
		var material := environment.sky.sky_material as ProceduralSkyMaterial
		material.sky_top_color = sky
		material.sky_horizon_color = fog
		material.ground_horizon_color = fog
		material.ground_bottom_color = sky.darkened(.38)
		material.sun_angle_max = 2.0 if mode == 1 else (8.0 if mode == 0 else 22.0)
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = ambient_energy
	environment.fog_light_color = fog
	environment.fog_density = density
	sun.light_energy = energy
	if is_instance_valid(snowfall) and is_instance_valid(snowfall.particles):
		snowfall.particles.amount_ratio = snow_ratio
		snowfall.wind(mode)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		var city = get_parent().get_node_or_null("Districts")
		if city != null and (city.xinhai or city.night_city): return
		if city != null and city.aurelia:
			city.chapter.lighting(not city.chapter.night)
		else:
			set_weather(mode + 1)
