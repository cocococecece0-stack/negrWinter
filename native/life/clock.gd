extends RefCounted
## One expedition clock, four water reservoirs. No wall-clock catch-up on load.
const Air = preload("res://native/environment/air_mass.gd")
const ZONES := ["morozov","aurelia","xinhai","noctis"]
const KEY := "living_time_v1"
const FRONT_SECONDS:=240.
# Offscreen integration follows the existing one-second cadence. Large
# intervals are sliced at absolute reservoir seconds and every weather
# boundary, never at render/physics frequency. Bound exceptional backlog
# per update; the existing persisted seconds cursor leaves any debt intact.
const GAP_QUANTUM:=1.
const GAP_BUDGET:=1440.
var seconds := 0.
var data := {}
var pending: Array = []
var worker := Air.new()
var source
var timeline
var _phase_steps:=1
var _phase_applied:=false
var _progress:Dictionary
# TimeDirector owns exceptional entry debt before the inactive Climate
# samples its mode. Ordinary Climate updates cannot run a second slice.
var rebind_draining:=false

func bind(progress: Dictionary, air):
	source = air
	_progress=progress
	_phase_steps=1
	_phase_applied=false
	rebind_draining=false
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

# Advance a shared reservoir using bounded physics steps, not a single
# enormous Euler step. Absolute-second alignment keeps partitions stable.
func _gap_interval(air,zone:int,night:bool,start:float,finish:float):
	if finish<=start: return
	worker.region=-1
	worker.evening=zone==1 and night
	worker.film_mm[zone]=air.film_mm[zone]
	var preset:int=air.preset_for(zone)
	worker.step(zone,preset,0.)
	var cursor:=start
	while cursor<finish-.000001:
		var stop:=minf(finish,(floor((cursor+.000001)/GAP_QUANTUM)+1.)*GAP_QUANTUM)
		worker._advance(zone,preset,stop-cursor,false)
		cursor=stop
	worker.step(zone,preset,0.)
	air.film_mm[zone]=worker.film_mm[zone]

func _gap_preset(air,zone:int,preset:int,night:bool):
	worker.region=-1
	worker.evening=zone==1 and night
	worker.film_mm[zone]=air.film_mm[zone]
	worker.step(zone,preset,0.)

# Apply only the reservoir state of each intermediate switch. Scene/audio
# side effects are published once, after the final crossed boundary.
func _gap_front(air,era:int):
	var night:bool=_progress.get("aurelia_night")==true
	var dark:bool=not night and _progress.get("aurelia_day")!=true
	_progress.aurelia_day=night
	_progress.aurelia_night=dark
	_progress.aurelia_rain=dark
	_gap_preset(air,1,int(dark),dark)
	var north:int=[0,2,0,1][posmod(era,4)]
	var canal:int=[0,3,2,1][posmod(era,4)]
	_progress.weather=north
	_gap_preset(air,0,north,false)
	_gap_preset(air,2,canal,false)

func _catch_up(air,active:int,night:bool,now:float,foreground:float)->bool:
	var cursor:=seconds
	var era:=floori((cursor+.000001)/FRONT_SECONDS)
	var finish:=minf(now,cursor+GAP_BUDGET)
	# State.step still owns this frame's foreground interval. All other
	# charts follow the catch-up cursor up to finish.
	var active_finish:=maxf(cursor,finish-foreground)
	for zone in 4:
		_flush(air,zone,night)
	while cursor<finish-.000001:
		var next_era:=floori((cursor+.000001)/FRONT_SECONDS)+1
		var boundary:=next_era*FRONT_SECONDS
		var stop:=minf(finish,boundary)
		var dark:bool=_progress.get("aurelia_night")==true
		for zone in 4:
			var until:=minf(stop,active_finish) if zone==active else stop
			_gap_interval(air,zone,dark,cursor,until)
		if stop>=boundary-.000001:
			_gap_front(air,next_era)
		cursor=stop
	# Never persist a future cursor if the bounded budget did not reach the
	# authoritative ledger. Subsequent updates continue the same debt.
	seconds=finish
	data.seconds=seconds
	air.region=-1
	_phase_steps=floori((seconds+.000001)/FRONT_SECONDS)-era
	_phase_applied=_phase_steps>0
	return _phase_applied

# Flush the fraction BEFORE a zone becomes the foreground integrator.
func advance(air, active: int, night: bool, dt: float, rebind_owner:=false) -> bool:
	if rebind_draining and not rebind_owner: return false
	_phase_applied=false
	var era := floori((seconds+.000001)/FRONT_SECONDS)
	if air.region!=active: _flush(air,active,night)
	if timeline:
		# Bound clocks are projections, never a second producer of world time.
		var now:=float(timeline.tick)/60.
		var foreground:=clampf(dt,0.,.5)
		dt=maxf(0.,now-seconds)
		if dt>foreground+.1:
			return _catch_up(air,active,night,now,foreground)
		seconds=now
	else:
		seconds+=dt
	data.seconds = seconds
	for i in 4:
		if i==active: continue
		pending[i] += dt
		if pending[i]>=.999999: _flush(air,i,night)
	_phase_steps=floori((seconds+.000001)/FRONT_SECONDS)-era
	return _phase_steps>0

func cycle_coast(scene, active: int):
	var progress: Dictionary = scene.world.progress
	if _phase_applied:
		if active==1:
			var chapter=scene.districts.chapter
			chapter.daytime=progress.get("aurelia_day")==true
			chapter.lighting(progress.get("aurelia_night")==true,false)
			chapter.set_rain(progress.get("aurelia_rain")==true,false)
		return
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
	var phase := floori((seconds+.000001)/FRONT_SECONDS)%4
	var north: int = [0,2,0,1][phase]
	var canal: int = [0,3,2,1][phase]
	climate.scene.world.progress.weather = north
	if not _phase_applied:
		for i in [0,2]:
			if active==i: continue
			_flush(source,i,false)
			worker.region = -1
			worker.film_mm[i] = source.film_mm[i]
			worker.step(i,north if i==0 else canal,0.)
	if active==0: climate.weather.set_weather(north)
	if active==2: climate.scene.districts.line.sky.select(canal)
