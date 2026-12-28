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
var cloud := 0.
var mist := 0.
var lightning := 0.
var age := 0.
var elapsed := 0.
var region := -1
var mode := -1
var phase := ""
var _speed := 0.
var _angle := 0.

func step(zone: int, preset: int, dt: float):
	var arrived := zone!=region
	if arrived or preset!=mode:
		age = 0.
		mode = preset
		region = zone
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
	match zone:
		Region.NORTH:
			var melt := smoothstep(36.,65.,age)*(1.-smoothstep(90.,117.,age))
			if preset==2:
				phase = "Метель"
				snow = 8.7
				heat = -9.
				speed = 12.8
				cover = 1.
			elif preset==1:
				phase = "Изморозь"
				snow = .65
				heat = -14.
				speed = 1.4
				rh = .93
				cover = .24
			else:
				phase = "Оттепель" if melt>.51 else "Снег"
				snow = 2.35*(1.-melt)
				heat = -3.+melt*6.
				speed = 3.1
				cover = .63-.33*melt
			direction = .34
		Region.COAST:
			var front := .5-.5*cos(age*.044)
			direction = 1.28-.91*front
			heat = 24.-front*3.
			speed = 2.1+front*2.4
			rh = .51
			cover = .09+front*.66
			phase = "Облачно" if cover>.44 else "Ясно"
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
			phase = "Канальная дымка" if preset!=3 else "Муссон"
			heat = 25. if preset!=1 else 21.
			rh = .84 if preset!=3 else .98
			speed = 2.4+squall*2.2
			haze = .26+squall*.46
			cover = .31+.3*squall
			direction = -.65+.44*squall
			if preset==3:
				rain = 13.+14.*squall
				speed += 5.
				direction += 1.
				cover = .94
		Region.CHASM:
			var wave := fmod(age,138.)
			var veil := smoothstep(19.,39.,wave)*(1.-smoothstep(81.,119.,wave))
			if preset==1: veil = 1.
			elif preset==2: veil = 0.
			phase = "Дождь" if veil>.18 else "Ночная дымка"
			rain = veil*9.5
			speed = 3.6+veil*4.3
			direction = 2.4
			heat = 7.
			cover = .46+.45*veil
			haze = .3+.43*veil
			rh = .89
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
	var peak := sin(elapsed*.86+.8*sin(elapsed*.37))*.49+sin(elapsed*1.73+.4)*.25
	gust = smoothstep(-.2,.72,peak)*clampf(_speed/7.,0.,1.)
	wind_velocity = Vector2.from_angle(_angle+.23*sin(elapsed*.58)+.085*sin(elapsed*2.1))*minf(18.,_speed*(.88+.54*gust))
	var melt_rate := 0.
	if zone==Region.NORTH:
		melt_rate = minf(powder_mm*3600./maxf(dt,.001),maxf(0.,temperature)*4.6)
		powder_mm = clampf(powder_mm+(snow_mm_h-melt_rate)*dt/3600.,0.,POWDER_MM)
	snow_cover = powder_mm/POWDER_MM if zone==Region.NORTH else 0.
	var drain := film_mm[zone]*(.009+.002*_speed)
	var evaporation := (.14+.047*maxf(0.,temperature)+.05*_speed)*(1.-humidity)
	var freeze := maxf(0.,-temperature)*.25
	film_mm[zone] = clampf(film_mm[zone]+dt*((rain_mm_h+melt_rate-evaporation-freeze)/3600.-drain),0.,FILM_MM)
	wetness = sqrt(film_mm[zone]/FILM_MM)
