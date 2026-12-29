extends RefCounted
## Let each authored preset establish its own destination. Only interpolate
## within a city. Never feed our tinted output back into the next exposure.
const Air = preload("res://native/environment/air_mass.gd")
const SKY := [&"sky_top_color",&"sky_horizon_color",&"ground_horizon_color",&"ground_bottom_color",&"sky_cover_modulate",&"sun_angle_max"]
const FOG := [&"fog_light_color",&"fog_density",&"ambient_light_color",&"ambient_light_energy",&"tonemap_exposure",&"fog_depth_begin",&"fog_depth_end",&"fog_sky_affect",&"fog_depth_curve",&"fog_light_energy",&"fog_sun_scatter"]
const SUN := [&"light_color",&"light_energy",&"light_specular",&"quaternion",&"shadow_bias",&"shadow_normal_bias",&"shadow_blur"]
var perspective := preload("res://native/environment/perspective.gd").new()
var visit := 0
var last := -1
var district := -1
var from := {}
var to := {}
var current := {}
var time := 3.
var flash_edge := false
var thunder_left := -1.
var source := Vector3.ZERO
signal thunder(position: Vector3)

func _read(obj: Object, keys: Array):
	for key in keys:
		to[key] = obj.get(key)

func _apply(obj: Object, keys: Array, u: float):
	for key in keys:
		var value = lerp(from[key],to[key],u)
		current[key] = value
		obj.set(key,value)

func update(scene, air: Air, dt: float):
	var env: Environment = scene.weather_environment.environment
	var sun: DirectionalLight3D = scene.weather_sun
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	if not sky: return
	var city = scene.districts
	var key := 10*air.region+air.mode
	if city.aurelia:
		key += 100*int(city.chapter.night)+200*int(city.chapter.daytime)
	var owner: Node = city.night_city if city.night_city else (city.line if city.xinhai else (city.chapter if city.aurelia else city))
	var arrived := air.region!=district or visit!=owner.get_instance_id()
	visit = owner.get_instance_id()
	var changed := arrived or key!=last
	if changed:
		district = air.region
		last = key
		if arrived:
			thunder_left = -1.
			flash_edge = false
		# Noctis F6 changes precipitation only. Its preset will not rewrite
		# the night palette on a rain toggle.
		if arrived or not city.night_city:
			_read(sky,SKY)
			_read(env,FOG)
			_read(sun,SUN)
			perspective.target(city,air,sky,to,arrived)
		from = to.duplicate() if arrived else current.duplicate()
		time = 3. if arrived else 0.
	if changed or time<3.:
		time = minf(time+dt,3.)
		var u := smoothstep(0.,3.,time)
		_apply(sky,SKY,u)
		perspective.project(sky,u,current.sky_cover_modulate)
		_apply(env,FOG,u)
		_apply(sun,SUN,u)
		if city.xinhai:
			city.line.sky.publish(sky)
		if city.aurelia:
			var art = city.chapter.art
			for mat in [city.tower_material,city.masonry,art.wall,art.street,art.curbs,art.lobby,art.quay]:
				if mat: mat.set_shader_parameter("horizon",sky.sky_horizon_color)
			for mat in [city.tower_material,city.masonry,art.wall]:
				mat.set_shader_parameter("zenith",sky.sky_top_color)
			var far_mat = city.chapter.skyline.distance_material
			far_mat.set_shader_parameter("sun_direction",sun.global_basis.z)
			far_mat.set_shader_parameter("sun_color",sun.light_color)
			far_mat.set_shader_parameter("sky_color",sky.sky_horizon_color)
	# Distant single pulses use the existing key and fill, no extra lights.
	var sheltered: bool = scene.get_node("Climate").indoors
	var flash := air.lightning*(.27 if city.night_city else .57)*(.14 if sheltered else 1.)
	perspective.illuminate(air,env,sun,current,flash)
	if thunder_left>=0.:
		thunder_left -= dt
		if thunder_left<0.: thunder.emit(source)
	if air.lightning>.07 and not flash_edge:
		var distance := 455.+279.*absf(sin(floor(air.age)*.69))
		source = scene.player.global_position+Vector3(.6,.48,-.64).normalized()*distance
		thunder_left = distance/343.
	flash_edge = air.lightning>.07
