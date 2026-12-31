extends RefCounted
## Water equivalent in mm, rates in mm/h, time in seconds, air velocity in m/s.
## Each region retains its own surface reservoir across a fast journey.
enum Region { NORTH, COAST, CANAL, CHASM }
const FILM_MM := .105
const POWDER_MM := .84
var film_mm := PackedFloat32Array([.011,0.,.019,.031])
var powder_mm := .32
var rainfall := 0.
var snowfall := 0.
var wetness := 0.
var snow_cover := 0.
var gust := 0.
var wind_velocity := Vector2.ZERO
var temperature := 0.
var rain_mm_h := 0.
var snow_mm_h := 0.
var humidity := .6
var evening := false
var cloud := 0.
var mist := 0.
var lightning := 0.
var age := 0.
var elapsed := 0.
var region := -1
var mode := -1
var phase := ""
var sequence := 0.
var _speed := 0.
var _angle := 0.
# Both Clock.worker and the live parcel read the same pressure solution.
# A disconnected Air remains usable for old checkpoints and authored overrides.
var chart
var local_band:=-1

# The expedition advances unattended reservoirs at a coarser cadence.
# The four live records are JSON numbers in existing progress, never history events.
const KEY := "climate_v2"
const LIMITS := [2,1,3,2]
const FIELDS := ["age","elapsed","rain_mm_h","snow_mm_h","cloud","mist","humidity",
	"temperature","_speed","_angle","wet_seconds","ice_mm","powder_mm"]
const MINIMUM := [0.,0.,0.,0.,0.,0.,0.,-60.,0.,-TAU,0.,0.,0.]
const MAXIMUM := [1.e9,1.e9,90.,30.,1.,1.,1.,60.,35.,TAU,1.e9,.18,POWDER_MM]
var records: Array = [{},{},{},{}]
var wet_seconds := 0.
var ice_mm := 0.
var ice := 0.
var slush := 0.
var visibility_m := 300.
var melt_mm_h := 0.

func bind(progress: Dictionary, slot := "slot_01"):
	var seed_value = progress.get("front_seed",null)
	if not (seed_value is float or seed_value is int) or not is_finite(seed_value):
		seed_value = slot.hash() & 65535
	progress["front_seed"] = clampi(int(seed_value),0,65535)
	sequence = float(progress["front_seed"])*TAU/65536.
	var saved = progress.get(KEY)
	if saved is Array and saved.size()==4:
		for zone in 4:
			var data = saved[zone]
			if not data is Dictionary: continue
			var valid := true
			for key in FIELDS+["mode","film"]:
				var v = data.get(key)
				if not (v is int or v is float) or not is_finite(v):
					valid = false
					break
			if not valid: continue
			var entry: Dictionary = records[zone]
			for j in FIELDS.size():
				entry[FIELDS[j]] = clampf(data[FIELDS[j]],MINIMUM[j],MAXIMUM[j])
			entry.mode = clampi(int(data.mode),0,LIMITS[zone])
			var hold=data.get("manual_slot")
			if (hold is float or hold is int) and is_finite(hold) and hold>=0. and hold<=1.e7:
				entry.manual_slot=int(hold)
			film_mm[zone] = clampf(data.film,0.,FILM_MM)
			entry.film = film_mm[zone]
	progress[KEY] = records

func preset_for(zone: int) -> int:
	return records[zone].get("mode",0)

func step(zone: int, preset: int, dt: float):
	var first := false
	var entry: Dictionary = records[zone]
	if zone!=region:
		first = entry.is_empty()
		region = zone
		if first:
			mode = -1
			elapsed = 0.
			wet_seconds = 0.
			ice_mm = 0.
		else:
			mode = entry.mode
			for field in FIELDS: set(field,entry[field])
	if mode!=preset:
		age = 0.
		mode = preset
	# Use a common integration interval for 30/60 Hz and cap catch-up after suspension.
	dt = clampf(dt,0.,.5)
	var count := maxi(1,ceili(dt*60.-.00001))
	for tick in count:
		_advance(zone,preset,dt/count,first and tick==0)
	entry.mode = mode
	entry.film = film_mm[zone]
	for field in FIELDS: entry[field] = get(field)

func _advance(zone: int, preset: int, dt: float, arrived: bool):
	elapsed += dt
	age += dt
	var rain := 0.
	var snow := 0.
	var heat := 0.
	var speed := 0.
	var direction := 0.
	var haze := 0.
	var cover := 0.
	var rh := .78
	lightning = 0.
	var scheduled:bool=chart!=null and records[zone].get("manual_slot",-1)!=chart.serial
	# Old preset curves are only for an unbound clock or a direct command.
	match -1 if scheduled else zone:
		Region.NORTH:
			var local := fmod(age,240.)
			var melt := smoothstep(36.,65.,local)*(1.-smoothstep(90.,117.,local))
			var shroud := smoothstep(118.,147.,local)*(1.-smoothstep(177.,204.,local))
			if preset==2:
				phase = "Метель"
				snow = 8.7
				heat = -9.
				speed = 12.8
				haze = .86+.1*sin(age*.103)
				cover = 1.
			elif preset==1:
				phase = "Изморозь"
				snow = .44
				haze = .19
				heat = -14.
				speed = 1.4
				rh = .93
				cover = .24
			else:
				phase = "Оттепель" if melt>.51 else "Снег"
				if shroud>.5: phase = "Снегопад"
				elif local>100. and local<122.: phase = "Гололёд"
				haze = .12+.34*melt+.23*shroud
				snow = (2.35+4.28*shroud)*(1.-melt)
				rain = melt*1.5
				heat = -3.+melt*6.
				speed = 3.1+shroud*2.6
				cover = .63-.33*melt+.28*shroud
			direction = .34
		Region.COAST:
			var front := .5-.5*cos(age*.044)
			direction = 1.28-.91*front
			heat = 24.-front*3.
			speed = 2.1+front*2.4
			rh = .51
			cover = .09+front*.66
			phase = "Облачно" if cover>.44 else "Ясно"
			if evening:
				heat -= 4.5
				rh = .81
				haze = .17
				phase = "Влажный вечер"
			if preset==1:
				var local := fmod(age,81.)
				var storm := smoothstep(10.,29.,local)*(1.-smoothstep(53.,79.,local))
				rain = 8.+storm*27.
				phase = "Гроза" if storm>.81 else ("Ливень" if storm>.36 else "Дождь")
				# Two distant sheet flashes, separated by seconds. No screen overlay.
				for when: float in [30.8,48.6]:
					var lag := local-when
					if lag>0. and lag<2.: lightning += smoothstep(0.,.22,lag)*exp(-3.*maxf(0.,lag-.22))
				speed = 5.+storm*6.
				heat = 17.
				rh = .97
				cover = .8+.2*storm
				haze = .64*storm
		Region.CANAL:
			var squall := .5-.5*cos(age*.093)
			phase = ("Ветер с моря" if squall>.62 else "Тихий канал") if preset!=3 else "Муссон"
			heat = 25. if preset!=1 else 21.
			rh = .84 if preset!=3 else .98
			speed = 1.1+squall*5.5
			haze = .26+squall*.46
			cover = .31+.3*squall
			direction = -.65+.44*squall
			if preset==3:
				rain = 13.+14.*squall
				speed += 5.
				direction += 1.
				cover = .94
				# Lightning only at the crest of a monsoon. Daylight owns
				# distance and delayed thunder, as on the other fronts.
				var lag:=fposmod(age,202.68)-33.78
				if lag>0. and lag<2.:
					lightning=smoothstep(0.,.31,lag)*exp(-3.6*maxf(0.,lag-.31))
		Region.CHASM:
			var wave := fmod(age,138.)
			var veil := smoothstep(19.,39.,wave)*(1.-smoothstep(81.,119.,wave))
			if preset==1: veil = 1.
			elif preset==2: veil = 0.
			phase = "Дождь" if veil>.18 else "Ночная дымка"
			var storm := veil*smoothstep(42.,56.,wave)*(1.-smoothstep(69.,84.,wave))
			if storm>.52: phase = "Ночной шторм"
			rain = veil*9.5+storm*12.
			speed = 3.6+veil*4.3+storm*5.3
			if veil>.8:
				var lag := wave-59.3
				if lag>0. and lag<2.: lightning = smoothstep(0.,.37,lag)*exp(-2.8*maxf(0.,lag-.37))
			direction = 2.4
			heat = 7.
			cover = .46+.45*veil
			haze = .3+.43*veil
			rh = .89
	if scheduled:
		var row:Dictionary=chart.cells[local_band if local_band>=0 else zone]
		var a:Dictionary=row.a
		var b:Dictionary=row.b
		var f:float=row.blend
		var flow:Vector2=a.wind.lerp(b.wind,f)
		speed=flow.length()
		direction=flow.angle()
		cover=lerpf(a.cloud,b.cloud,f)
		haze=lerpf(a.haze,b.haze,f)
		rh=lerpf(a.humid,b.humid,f)
		heat=lerpf(a.t,b.t,f)
		rain=lerpf(a.rain,b.rain,f)
		snow=lerpf(a.snow,b.snow,f)
		lightning=row.flash
		phase=chart.caption(row.id)
	var blend := 1. if arrived else 1.-exp(-dt*.91)
	rain_mm_h = lerpf(rain_mm_h,rain,blend)
	snow_mm_h = lerpf(snow_mm_h,snow,blend)
	rainfall = sqrt(clampf(rain_mm_h/35.,0.,1.))
	snowfall = sqrt(clampf(snow_mm_h/8.7,0.,1.))
	cloud = lerpf(cloud,cover,blend)
	mist = lerpf(mist,haze,blend)
	humidity = lerpf(humidity,rh,blend)
	temperature = lerpf(temperature,heat,blend)
	_speed = lerpf(_speed,speed,blend)
	_angle = lerp_angle(_angle,direction,blend)
	var peak := sin(elapsed*.86+.8*sin(elapsed*.37+sequence))*.49+sin(elapsed*1.73+.4+sequence)*.25
	gust = smoothstep(-.2,.72,peak)*clampf(_speed/7.,0.,1.)
	wind_velocity = Vector2.from_angle(_angle+.23*sin(elapsed*.58)+.085*sin(elapsed*2.1+sequence))*minf(18.,_speed*(.88+.54*gust))
	visibility_m = lerpf(346.,59.,mist)
	wet_seconds = wet_seconds+dt if rain_mm_h+snow_mm_h>.12 else 0.
	var melt_rate := 0.
	if zone==Region.NORTH:
		melt_rate = minf(powder_mm*3600./maxf(dt,.001),maxf(0.,temperature)*4.6)
		powder_mm = clampf(powder_mm+(snow_mm_h-melt_rate)*dt/3600.,0.,POWDER_MM)
	snow_cover = powder_mm/POWDER_MM if zone==Region.NORTH else 0.
	var drain := film_mm[zone]*(.009+.002*_speed)
	var evaporation := (.14+.047*maxf(0.,temperature)+.05*_speed)*(1.-humidity)
	var liquid := maxf(0.,film_mm[zone]+dt*((rain_mm_h+melt_rate-evaporation)/3600.-drain))
	var freeze := minf(liquid,minf(.18-ice_mm,maxf(0.,-temperature)*dt*.25/3600.))
	var thaw := minf(ice_mm,maxf(0.,temperature)*dt*2.7/3600.)
	ice_mm += freeze-thaw
	melt_mm_h = melt_rate
	film_mm[zone] = clampf(liquid+thaw-freeze,0.,FILM_MM)
	wetness = sqrt(film_mm[zone]/FILM_MM)
	ice = sqrt(ice_mm/.18)
	slush = wetness*smoothstep(-1.4,1.8,temperature)*smoothstep(0.,.31,snow_cover)

# One compact cursor on a real gameplay event. No per-tick history.
func cursor() -> Array:
	var data := [region,mode,film_mm[region]]
	for key in FIELDS: data.append(get(key))
	return data

func resume(data: Variant) -> bool:
	if not data is Array or data.size()!=3+FIELDS.size(): return false
	for value in data:
		if not (value is float or value is int) or not is_finite(value): return false
	if data[0]!=region or data[1]<0 or data[1]>LIMITS[region]: return false
	for i in FIELDS.size():
		set(FIELDS[i],clampf(data[i+3],MINIMUM[i],MAXIMUM[i]))
	mode = int(data[1])
	film_mm[region] = clampf(data[2],0.,FILM_MM)
	step(region,mode,0.)
	return true
