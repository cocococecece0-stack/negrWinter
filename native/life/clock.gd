extends RefCounted
## One expedition clock, four water reservoirs. No wall-clock catch-up on load.
const Air = preload("res://native/environment/air_mass.gd")
const ZONES := ["morozov","aurelia","xinhai","noctis"]
const KEY := "living_time_v1"
var seconds := 0.
var data := {}
var pending: Array = []
var worker := Air.new()
var source
var timeline
var _phase_steps:=1

func bind(progress: Dictionary, air):
	source = air
	var old = progress.get(KEY)
	if not old is Dictionary: old = {}
	var value = old.get("seconds")
	if (value is float or value is int) and is_finite(value):
		seconds = clampf(value,0.,1.e9)
	else: seconds = 0.
	pending = [0.,0.,0.,0.]
	var rest = old.get("pending")
	if rest is Array and rest.size()==4:
		for i in 4:
			var v = rest[i]
			if (v is float or v is int) and is_finite(v): pending[i] = clampf(v,0.,1.)
	data = {"seconds":seconds,"pending":pending}
	progress[KEY] = data
	worker.records = air.records
	worker.sequence = air.sequence
	for zone in 4:
		if not air.records[zone].is_empty(): continue
		var initial := 0
		if zone==0 and progress.get("weather") in [1,2]: initial = int(progress.weather)
		if zone==1: initial = int(progress.get("aurelia_rain")==true)
		worker.region = -1
		worker.film_mm[zone] = air.film_mm[zone]
		worker.evening = zone==1 and progress.get("aurelia_night")==true
		worker.step(zone,initial,0.)

func _flush(air, zone: int, night: bool):
	if pending[zone]<=0.: return
	worker.region = -1
	worker.evening = zone==1 and night
	worker.film_mm[zone] = air.film_mm[zone]
	var preset: int = air.preset_for(zone)
	worker.step(zone,preset,0.)
	worker._advance(zone,preset,pending[zone],false)
	worker.step(zone,preset,0.)
	air.film_mm[zone] = worker.film_mm[zone]
	pending[zone] = 0.

# Flush the fraction BEFORE a zone becomes the foreground integrator.
func advance(air, active: int, night: bool, dt: float) -> bool:
	var era := floori((seconds+.000001)/240.)
	if air.region!=active: _flush(air,active,night)
	if timeline:
		# Bound clocks are projections, never a second producer of world time.
		var now:=float(timeline.tick)/60.
		var foreground:=clampf(dt,0.,.5)
		dt=maxf(0.,now-seconds)
		if dt>foreground+.1:
			# Sleep and long Atlas stays use the same bounded catch-up as
			# unloaded charts. State.step still owns this frame's interval.
			pending[active]+=dt-foreground
			_flush(air,active,night)
			air.region=-1
		seconds=now
	else:
		seconds+=dt
	data.seconds = seconds
	for i in 4:
		if i==active: continue
		pending[i] += dt
		if pending[i]>=.999999: _flush(air,i,night)
	_phase_steps=floori((seconds+.000001)/240.)-era
	return _phase_steps>0

func cycle_coast(scene, active: int):
	var progress: Dictionary = scene.world.progress
	var night: bool = progress.get("aurelia_night")==true
	var day: bool = progress.get("aurelia_day")==true
	# Compose all skipped switches without replaying audio or city visits.
	for i in posmod(_phase_steps-1,3):
		var was_night:=night
		night=not day and not night
		day=was_night
	var dark := not day and not night
	progress.aurelia_day = night
	progress.aurelia_night = dark
	progress.aurelia_rain = dark
	if active==1:
		var chapter = scene.districts.chapter
		chapter.daytime = night
		chapter.lighting(dark,false)
		chapter.set_rain(dark,false)
	else:
		worker.region = -1
		worker.film_mm[1] = source.film_mm[1]
		worker.evening = dark
		worker.step(1,int(dark),0.)

func cycle_fronts(climate, active: int):
	var phase := floori((seconds+.000001)/240.)%4
	var north: int = [0,2,0,1][phase]
	var canal: int = [0,3,2,1][phase]
	climate.scene.world.progress.weather = north
	for i in [0,2]:
		if active==i: continue
		_flush(source,i,false)
		worker.region = -1
		worker.film_mm[i] = source.film_mm[i]
		worker.step(i,north if i==0 else canal,0.)
	if active==0: climate.weather.set_weather(north)
	if active==2: climate.scene.districts.line.sky.select(canal)
