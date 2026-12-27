extends Node3D
## Local spill from seals, workshops and tower machinery. Only nearby anchors
## get real light nodes. Emissive geometry stays visible beyond the light budget.
const COOL := Color("6bbace")
const WARM := Color("ffa354")
const PINK := Color("d3839f")
var host
var anchors: Array[Vector3] = []
var colours: Array[Color] = []
var slots: Array[OmniLight3D] = []
var selected := PackedInt32Array()
var delay := 0.

func setup(owner_city):
	host = owner_city
	host.city.scene.get_node("Weather").weather_changed.connect(_night)
	var profile = preload("res://native/morozov_visual_profile.gd")
	var count := 3 if profile.mobile() else 6
	for i in count:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 10.
		lamp.omni_attenuation = 1.4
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
	sky.sky_top_color = Color("060922")
	sky.sky_horizon_color = Color("394571")
	sky.ground_horizon_color = sky.sky_horizon_color
	env.fog_light_color = Color("2e3058")
	env.fog_density = .0063
	env.ambient_light_color = Color("828abb")
	env.ambient_light_energy = .46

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
		var lit: bool = (host.streets.bits & (1<<i))!=0
		_add(origin+Vector3(0,4,88),host.streets.COLORS[i] if lit else PINK)
		_add(origin+Vector3(9,3,65),WARM)
	if host.streets.delivery==3:
		for i in 10: _add(Vector3(10+i*20,3,70),WARM)
	if host.tower and host.court==1:
		var tower = host.tower
		_add(tower.position+Vector3(-4,3,0),WARM)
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
		lamp.light_energy = 2.35*(1.-smoothstep(10.,18.,sqrt(best)))
