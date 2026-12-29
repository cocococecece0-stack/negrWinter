extends Node
## One controller per expedition. Authored presets remain the source of truth.
const Air = preload("res://native/environment/air_mass.gd")
var history := preload("res://native/environment/history.gd").new()
var journal := preload("res://native/life/journal.gd").new()
var clock := preload("res://native/life/clock.gd").new()
var state := Air.new()
var scene
var weather
var noctis_mode := 0
var rainfall: float:
	get: return state.rainfall
var snowfall: float:
	get: return state.snowfall
var wetness: float:
	get: return state.wetness
var snow_cover: float:
	get: return state.snow_cover
var gust: float:
	get: return state.gust
var wind_velocity: Vector2:
	get: return state.wind_velocity
var _published := false
var spray := preload("res://native/environment/spray.gd").new()
var sound := preload("res://native/environment/soundscape.gd").new()
var contact := preload("res://native/environment/contact.gd").new()
var canopy := preload("res://native/environment/canopy.gd").new()
var daylight := preload("res://native/environment/daylight.gd").new()
var showers := preload("res://native/environment/showers.gd").new()
var indoors: bool:
	get: return canopy.inside

func _physics_process(dt: float):
	var camera := get_viewport().get_camera_3d()
	if camera:
		canopy.sample(scene,camera.global_position,dt)
		spray.update(self,camera,dt)
	contact.update(self,dt)


func _ready():
	scene = get_parent()
	weather = scene.get_node("Weather")
	state.bind(scene.world.progress,scene.world.save_slot)
	clock.bind(scene.world.progress,state)
	noctis_mode = state.preset_for(Air.Region.CHASM)
	var props := preload("res://native/environment/props.gd").new()
	props.name = "PropResponse"
	add_child(props)
	props.setup(scene)
	props.struck.connect(contact.on_struck)
	sound.attach(self,props)
	spray.attach(self)
	journal.attach(self)
	history.connect_world(self)
	var life := preload("res://native/life/actions.gd").new()
	life.name = "Life"
	add_child(life)
	life.setup(self)
	_process(0.)

func _unhandled_key_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F6:
		if scene.districts.night_city and not scene.transit.opened:
			noctis_mode = (noctis_mode+1)%3
			get_viewport().set_input_as_handled()

func _process(dt: float):
	var city = scene.districts
	var zone := Air.Region.NORTH
	var mode: int = weather.mode
	if city.night_city:
		zone = Air.Region.CHASM
		mode = noctis_mode
	elif city.xinhai:
		zone = Air.Region.CANAL
		if state.region!=zone and city.line.sky.mode==0 and state.preset_for(zone)!=0:
			city.line.sky.select(state.preset_for(zone))
		mode = city.line.sky.mode
	elif city.aurelia:
		zone = Air.Region.COAST
		mode = int(city.chapter.raining)
	dt = 0. if scene.transit.opened else clampf(dt,0.,.5)
	var change := clock.advance(state,zone,scene.world.progress.get("aurelia_night")==true,dt)
	if change:
		scene.world.begin_batch()
		clock.cycle_coast(scene,zone)
		if zone==Air.Region.COAST: mode = int(city.chapter.raining)
		if city.active:
			clock.cycle_fronts(self,zone)
			if zone==Air.Region.NORTH: mode = weather.mode
			if zone==Air.Region.CANAL: mode = city.line.sky.mode
	state.evening = zone==Air.Region.COAST and city.chapter.night
	state.step(zone,mode,dt)
	if change: scene.world.end_batch()
	RenderingServer.global_shader_parameter_set(&"world_film",Vector4(rainfall,wetness,snow_cover,gust))
	RenderingServer.global_shader_parameter_set(&"world_wind",wind_velocity)
	_published = true
	daylight.update(scene,state,dt)
	var camera := get_viewport().get_camera_3d()
	if camera: showers.apply(self,camera.global_position,dt)
	if camera: sound.update(self,camera.global_position,dt)

func _exit_tree():
	history.disconnect_world()
	if _published:
		RenderingServer.global_shader_parameter_set(&"world_film",Vector4.ZERO)
		RenderingServer.global_shader_parameter_set(&"world_wind",Vector2.ZERO)
