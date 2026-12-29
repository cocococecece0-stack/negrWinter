extends Node
## One velocity field for the active expedition, independent of streamed cells.
## History is in metres and seconds. Never join two sides of a fast-travel jump.
const LAGS := [0., .075, .158, .265, .385]
const KEYS := [&"flora_body", &"flora_trail1", &"flora_trail2", &"flora_trail3", &"flora_trail4"]
var clock := 0.
var speed := 0.
var wet := 0.
var snow := 0.
var heading := .3
var sector := -1
var trail: Array[Vector4] = []
var samples := PackedVector4Array()
# Two world-space load modes instead of per-tree state. Each keeps its
# own displacement and velocity. Leaves interpolate between both bands.
var heavy := Vector2.ZERO
var light := Vector2.ZERO
var weather
var scene

func _ready():
	scene = get_parent()
	weather = scene.get_node("Weather")
	samples.resize(KEYS.size())
	_process(0.)

# Exposure, compass direction, rain film, extra snow.
func climate() -> Vector4:
	var city = scene.districts
	if city.night_city: return Vector4(.23,2.4,0.,0.)
	if city.xinhai:
		var storm: bool = city.line.sky.mode == 3
		return Vector4(.84 if storm else .21,.36 if storm else -.65,float(storm),0.)
	if city.aurelia:
		var rain: bool = city.chapter.raining
		return Vector4(.64 if rain else .13,.36 if rain else 1.28,float(rain),0.)
	var blizzard: bool = weather.mode == 2
	return Vector4(.98 if blizzard else (.05 if weather.mode == 1 else .19),.32,0.,float(blizzard))

func track(at: Vector3, reset: bool):
	if reset or (not trail.is_empty() and at.distance_squared_to(Vector3(trail[-1].x,trail[-1].y,trail[-1].z)) > 9.):
		trail.clear()
	trail.append(Vector4(at.x,at.y,at.z,clock))
	while trail.size()>2 and trail[1].w < clock-LAGS[-1]:
		trail.pop_front()
	var j := trail.size()-1
	for k in LAGS.size():
		var t: float = clock-LAGS[k]
		while j>0 and trail[j-1].w>=t: j -= 1
		var p := trail[j]
		var drive := .0
		if j>0:
			var a := trail[j-1]
			var dt := maxf(.0001,p.w-a.w)
			var distance := Vector2(p.x-a.x,p.z-a.z).length()
			drive = clampf(distance/(dt*8.),0.,1.)
			p = a.lerp(p,clampf((t-a.w)/dt,0.,1.))
		p.w = .47+.53*drive
		samples[k] = p

# Exact solution for a constant target over dt, in seconds. The underdamped
# response remains bounded when rendering stalls or the tick rate changes.
static func spring(state: Vector2, target: float, dt: float, omega: float, ratio: float) -> Vector2:
	var decay := ratio*omega
	var frequency := omega*sqrt(1.-ratio*ratio)
	var a := state.x-target
	var b := (state.y+decay*a)/frequency
	var angle := frequency*dt
	var settle := exp(-decay*dt)
	var x := settle*(a*cos(angle)+b*sin(angle))
	var v := settle*frequency*(b*cos(angle)-a*sin(angle))-decay*x
	return Vector2(target+x,v)

func advance(load_factor: float, dt: float, reset: bool):
	if reset:
		heavy = Vector2(load_factor,0.)
		light = heavy
	else:
		heavy = spring(heavy,load_factor,dt,5.4,.61)
		light = spring(light,load_factor,dt,14.2,.43)

func _process(delta: float):
	var now: int = scene.districts.district
	var change := now != sector
	sector = now
	var state := climate()
	clock += delta
	var fade := 1. if change else 1.-exp(-delta*2.1)
	speed = lerpf(speed,state.x,fade)
	heading = lerp_angle(heading,state.y,fade)
	wet = lerpf(wet,state.z,fade)
	snow = lerpf(snow,state.w,fade)
	var gust := .72+.21*sin(clock*1.71)+.17*sin(clock*3.09+.64)
	var dir := Vector2.from_angle(heading+.21*sin(clock*.53))
	var load_factor := speed*gust
	var rain_film := wet
	var powder := snow
	var atmosphere = scene.get_node_or_null("Climate")
	if atmosphere:
		var flow: Vector2 = atmosphere.wind_velocity
		if flow.length_squared()>.0001: dir = flow.normalized()
		load_factor = clampf(flow.length()/13.,0.,1.2)
		rain_film = atmosphere.wetness
		powder = atmosphere.snow_cover
	advance(load_factor,delta,change)
	# Only two previously unused channels are required for the spring
	# residuals. The seven existing scene uniforms still cover every mesh.
	RenderingServer.global_shader_parameter_set(&"flora_wind",Vector4(dir.x,dir.y,clock,load_factor))
	RenderingServer.global_shader_parameter_set(&"flora_weather",Vector4(rain_film,powder,heavy.x-load_factor,light.x-load_factor))
	track(scene.player.global_position,change)
	# A signed last sample replaces only the weak rebound for 370 ms.
	# Never join the two sides of a travel or brush roots through a window.
	if atmosphere and not change and not atmosphere.indoors and atmosphere.contact.pulse.w>.001:
		var impulse: Vector4 = atmosphere.contact.pulse
		impulse.w = -smoothstep(0.,1.,impulse.w)
		samples[4] = impulse
	for k in KEYS.size():
		RenderingServer.global_shader_parameter_set(KEYS[k],samples[k])
