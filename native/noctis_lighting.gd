extends Node3D
## Local spill from seals, workshops and tower machinery. Only nearby anchors
## get real light nodes. Emissive geometry stays visible beyond the light budget.
const COOL := Color("6bbace")
const WARM := Color("ffc079")
const PINK := Color("d3839f")
var host
var anchors: Array[Vector3] = []
var colours: Array[Color] = []
var slots: Array[OmniLight3D] = []
var selected := PackedInt32Array()
var delay := 0.
var material: ShaderMaterial
var spill_points := PackedVector4Array()
var saved := {}

func setup(owner_city):
	host = owner_city
	material = preload("res://assets/noctis/finish.gd").material()
	spill_points.resize(6)
	host.city.scene.get_node("Weather").weather_changed.connect(_night)
	var profile = preload("res://native/morozov_visual_profile.gd")
	var count := 3 if profile.mobile() else 6
	for i in count:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 11.
		lamp.omni_attenuation = 1.52
		lamp.light_energy = 0.
		lamp.shadow_enabled = false
		lamp.hide()
		add_child(lamp)
		slots.append(lamp)
		selected.append(-1)
	rebuild()

# Districts applies the shared preset first. Only tint this visit, including
# same-frame journeys where the previous city is detached pending deletion.
func _night(_mode: int):
	if not is_inside_tree() or host.city.night_city!=host: return
	var env: Environment = host.city.scene.weather_environment.environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	if saved.is_empty():
		for key in ["fog_mode","fog_depth_begin","fog_depth_end","fog_depth_curve","fog_sky_affect",
				"glow_bloom","glow_intensity","tonemap_mode","tonemap_agx_white"]:
			saved[key] = env.get(key)
	sky.sky_top_color = Color("080f20")
	sky.sky_horizon_color = Color("344462")
	sky.ground_horizon_color = Color("192338")
	sky.ground_bottom_color = Color("080e1d")
	sky.sky_cover = load("res://assets/noctis/overcast.jpg")
	sky.sky_cover_modulate = Color("3c485c")
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 12.8
	env.glow_bloom = 0.
	env.glow_intensity = .24
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 24.
	env.fog_depth_end = 275.
	env.fog_depth_curve = 1.27
	env.fog_density = .91
	env.fog_sky_affect = .17
	env.fog_light_color = Color("1b2436")
	env.ambient_light_color = Color("a0a4aa")
	env.ambient_light_energy = .44
	var moon: DirectionalLight3D = host.city.scene.weather_sun
	moon.light_color = Color("d5dfec")
	moon.light_energy = .47

func _exit_tree():
	if saved.is_empty() or not is_instance_valid(host.city.scene): return
	var env: Environment = host.city.scene.weather_environment.environment
	for key in saved: env.set(key,saved[key])
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_cover = null
	sky.sky_cover_modulate = Color.WHITE

func _add(p: Vector3, colour: Color):
	anchors.append(p)
	colours.append(colour)

func rebuild():
	anchors.clear()
	colours.clear()
	for i in 3:
		var origin := Vector3(i*100.,0,0)
		var tint := COOL if host.progress>i else WARM
		_add(origin+host.SEALS[i]+Vector3(0,2,-1),tint)
		_add(origin+Vector3(0,3,-31),tint)
		_add(origin+Vector3(0,3,38),tint)
		for side in [-1.,1.]:
			for j in 5:
				_add(origin+Vector3(side*(6+j*4),4.15,65),WARM)
			for j in 2:
				_add(origin+Vector3(side*(5.84+j*3.),3.24,78.24),WARM)
			for z in [5.,16.,27.]:
				_add(origin+Vector3(5.25*side,4.,z),WARM)
			for j in 3:
				_add(origin+Vector3(15.95*side,3.1,78.+8.*j),WARM)
		var lit: bool = (host.streets.bits & (1<<i))!=0
		if lit:
			for x in [-4.,0.,4.]:
				for z in [84.,89.,94.]:
					_add(origin+Vector3(x,6.04,z),WARM)
		_add(origin+Vector3(0,3.25,90),WARM if lit else PINK)
		_add(origin+Vector3(9,3,65),WARM)
		for j in 7:
			for side in [-1,1]:
				_add(origin+Vector3(side*27.8,2.61,74.+4.*j),WARM)
	if host.streets.delivery==3:
		for i in 10: _add(Vector3(10+i*20,3,70),WARM)
	if host.tower and host.court==1:
		var tower = host.tower
		_add(tower.position+Vector3(-4,3,0),WARM)
		for side: int in [-1,1]:
			for z in [-7.,0.,7.]:
				_add(tower.position+Vector3(11.95*side,35.7,z-64.),WARM)
				_add(tower.position+Vector3(11.95*side,35.7,z+64.),WARM)
			_add(tower.position+Vector3(6.4*side,35.6,-11.),WARM)
			for k in 5:
				var x := 2.38 if k%2 else -2.38
				_add(tower.position+Vector3(x,33.89,side*(16.+k*8.)),WARM)
		for i in 3:
			_add(tower.position+tower.LOCATIONS[i]+Vector3.UP*3.,COOL if tower.bits & (1<<i) else PINK)
		_add(tower.position+tower.ROOF+Vector3(0,2,-7),COOL)
	delay = 0.

func _physics_process(dt: float):
	if host.city.scene.transit.opened: return
	delay -= dt
	if delay>0.: return
	delay = .10
	var p := to_local(host.city.scene.player.global_position)
	selected.fill(-1)
	spill_points.fill(Vector4.ZERO)
	for i in slots.size():
		var best := 18.*18.
		for j in anchors.size():
			var d := p.distance_squared_to(anchors[j])
			if d<best and not selected.has(j):
				best = d
				selected[i] = j
		var lamp := slots[i]
		var index := selected[i]
		lamp.visible = index>=0
		if index<0: continue
		lamp.position = anchors[index]
		lamp.light_color = colours[index]
		lamp.light_energy = (4.32 if lamp.light_color==WARM else 1.35)*(1.-smoothstep(10.,18.,sqrt(best)))
		var point := lamp.position
		if lamp.light_color.r>lamp.light_color.b:
			spill_points[i] = Vector4(point.x,point.y,point.z,lamp.light_energy*.34)
	material.set_shader_parameter("spill",spill_points)
