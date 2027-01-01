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
var forecast:=preload("synoptic.gd").new()
var automatic_id:=""
var previous_band:=-1
var last_command:=-1
var last_slot:=-1
var applied_state:=0
var restoring_front:=false
var front_batch:=false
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

func _apply_front(zone:int,observed:int)->int:
	var city=scene.districts
	var band:int=4 if city.country.outside else zone
	var slot:int=forecast.serial
	var entry:Dictionary=state.records[zone]
	var arrived:=band!=previous_band or applied_state!=state.get_instance_id()
	# Commands from the real weather controls take priority for the rest
	# of this interval. Old saves without this optional numeric key are valid.
	var commanded:=not arrived and last_slot==slot and observed!=last_command
	# A district's own enter() restores its default before our first tick.
	# A non-default selection made in that same frame is already player input.
	if arrived and observed!=0:
		if zone in [0,1,3] and observed!=int(entry.get("mode",0)):commanded=true
		# Canal enter starts in mode zero. A non-default request between
		# travel and our first frame can match the inactive forecast. Do
		# not confuse it with a journal load (fresh air object).
		if zone==2 and applied_state==state.get_instance_id():commanded=true
	if commanded and not restoring_front:
		entry.manual_slot=slot
		# Explicit preset starts its own storm curve, not a random point
		# in the previous (possibly inactive) storm's lightning pulse.
		entry.age=0.
		if state.region==zone:state.age=0.
		entry.mode=observed
	var manual:bool=entry.get("manual_slot",-1)==slot
	var mode:int=entry.mode if manual or restoring_front else forecast.switch_for(band)
	if band==4 and zone!=0 and not manual:mode=forecast.switch_for(zone)
	automatic_id="" if manual else forecast.cells[band].id
	state.local_band=band
	var h:=forecast.hour(clock.seconds)
	var dark:=h<5.8 or h>=18.45
	var day:=h>=7. and h<17.15
	var progress:Dictionary=scene.world.progress
	var swap:bool=arrived or last_slot!=slot or observed!=mode
	if zone==1 and (city.chapter.night!=dark or city.chapter.daytime!=day):swap=true
	if swap:
		front_batch=true
		scene.world.begin_batch()
		# Remote climate rows, not a second set of state objects. The existing
		# Clock flushes their fractional advances before a chart transfer.
		for j in 4:
			var row:Dictionary=state.records[j]
			if row.get("manual_slot",-1)!=slot:
				row.erase("manual_slot")
				row.mode=mode if j==zone else forecast.switch_for(j)
		progress.weather=state.records[0].mode
		progress.aurelia_rain=state.records[1].mode==1
		progress.aurelia_night=dark
		progress.aurelia_day=day
		noctis_mode=state.records[3].mode
		match zone:
			0:
				if observed!=mode:weather.set_weather(mode)
			1:
				city.chapter.daytime=day
				city.chapter.lighting(dark,false)
				if observed!=mode:city.chapter.set_rain(mode==1,false)
			2:
				if observed!=mode:city.line.sky.select(mode)
	last_command=mode
	last_slot=slot
	previous_band=band
	applied_state=state.get_instance_id()
	return mode

func _process(dt: float):
	var city = scene.districts
	var zone := Air.Region.NORTH
	var mode: int = weather.mode
	if city.night_city:
		zone = Air.Region.CHASM
		mode = noctis_mode
	elif city.xinhai:
		zone = Air.Region.CANAL
		if not clock.timeline and state.region!=zone and city.line.sky.mode==0 and state.preset_for(zone)!=0:
			city.line.sky.select(state.preset_for(zone))
		mode = city.line.sky.mode
	elif city.aurelia:
		zone = Air.Region.COAST
		mode = int(city.chapter.raining)
	dt = 0. if scene.transit.opened else clampf(dt,0.,.5)
	var bound:bool=clock.timeline!=null
	if bound:
		var now:=float(clock.timeline.tick)/60.
		# Journal restores the checkpoint reservoirs just before ledger.macro().
		# A zero-duration rebind must not flush the discarded future into them.
		if dt==0.:now=clock.seconds
		# The scene clock is a projection. Do not advance the reservoirs
		# merely because a render frame (or an OS resume callback) occurred.
		dt=clampf(now-clock.seconds,0.,.5)
		forecast.sample(int(scene.world.progress.front_seed),now)
		state.chart=forecast
		clock.worker.chart=forecast
	var change:=false
	if not bound or dt>0.:
		change=clock.advance(state,zone,scene.world.progress.get("aurelia_night")==true,dt)
	if bound:
		mode=_apply_front(zone,mode)
	elif change:
		scene.world.begin_batch()
		clock.cycle_coast(scene,zone)
		if zone==Air.Region.COAST: mode = int(city.chapter.raining)
		if city.active:
			clock.cycle_fronts(self,zone)
			if zone==Air.Region.NORTH: mode = weather.mode
			if zone==Air.Region.CANAL: mode = city.line.sky.mode
	state.evening = zone==Air.Region.COAST and city.chapter.night
	state.step(zone,mode,dt)
	# Publish the mode and the corresponding reservoir sample together.
	if front_batch or (change and not bound):
		front_batch=false
		scene.world.end_batch()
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
