extends RefCounted
## Pilot state shared by Atlas and Expedition. Velocity is in world m/s.
## Hosts retain their own collision solver and coordinate frame.
## Subscribe on game.flight or game.player.flight. SI except labelled km/h.
## Emitted after host collision resolution, never from an intermediate substep.
signal flight_changed(sample: Dictionary)
var _last_phase:=""
var _due:=0.
var _target_air:=Vector3.ZERO
var _target_gust:=0.
var _ambient_sampled:=false
var _above:=0.
var _headroom:=.22
var _zoom:=0.
var _pull_lock:=false
var _boost:=false
var _land:=false
var load_factor:=0.
const LABELS := {"takeoff":"Взлёт","deploy":"Раскрытие","climb":"Набор","boost":"Разгон",
	"glide":"Планирование","bank":"Вираж","dive":"Пике","recover":"Выход","brake":"Торможение",
	"approach":"К площадке","landing":"Заход","flare":"Выравнивание","freefall":"Падение","tether":"Нить","folded":"Сложено"}
var phase:="folded"
var heading:=0.
var bank:=0.
var grade:=0.
var turn_rate:=0.
var elapsed:=0.
var enabled:=false
var takeoff:=false
var unpowered:=false
var recovering:=0.
var boost_left:=0.
var agl:=0.
var measured:=Vector3.ZERO
var wind:=Vector3.ZERO
var gust:=0.
var look:=Vector2.ZERO
var hold:=0.
var lens_pitch:=-.115
var lens_roll:=0.
var lens_yaw:=0.
var distance:=3.65
var normal:=Vector3.UP
var surface_known:=true
var vicinity:=preload("res://native/transport/vehicle_registry/vicinity.gd").new()

func deploy(yaw:float, velocity:Vector3, from_floor:bool):
	enabled=true
	_last_phase=""
	_pull_lock=false
	_due=0.
	_boost=false
	_land=false
	load_factor=0.
	_zoom=smoothstep(17.,65.,velocity.length())
	_headroom=lerpf(.22,.48,smoothstep(2.,20.,agl))
	takeoff=from_floor
	elapsed=0.
	heading=yaw
	phase="takeoff" if takeoff else "deploy"
	measured=velocity
	lens_yaw=yaw
	lens_pitch=-.115
	lens_roll=0.
	bank=0.
	turn_rate=0.
	grade=0.
	recovering=0.
	look=Vector2.ZERO
	hold=0.
	normal=Vector3.UP

func snapshot()->Dictionary:
	return {"state":phase,"enabled":enabled,"height_m":agl,"surface_known":surface_known,
		"speed_kmh":measured.length()*3.6,"vertical_mps":measured.y,"bank_rad":bank,
		"pitch_rad":grade,"boost":_boost,"land":_land,"glide":phase in ["glide","bank"],
		"above_clouds":_above,"wind_mps":wind,"wing_load":load_factor}

func _notify():
	if phase==_last_phase and _due>0.: return
	_last_phase=phase
	_due=.0833
	if flight_changed.has_connections(): flight_changed.emit(snapshot())

func fold(landed:=false):
	var was_active:=enabled
	phase="folded" if landed else "freefall"
	enabled=false
	look=Vector2.ZERO
	hold=0.
	boost_left=0.
	turn_rate=0.
	bank=0.
	_boost=false
	_land=landed
	if landed: agl=0.
	if was_active: _notify()

func dash():
	if enabled: boost_left=.62

func scan(delta:Vector2):
	look=(look+delta).clamp(Vector2(-1.85,-.88),Vector2(1.85,.86))
	hold=.68

func sample_air(scene:Node):
	var render=scene.get_node_or_null("RenderV4")
	var air:=Vector3.ZERO
	if render and render.last_wind.is_finite():
		air=render.last_wind
		_target_gust=clampf(render.light.mix_state.get("gust",0.),0.,1.)
		_above=clampf(render.light.mix_state.get("above",0.),0.,1.)
	else:
		var climate=scene.get_node_or_null("Climate")
		if climate: air=Vector3(climate.wind_velocity.x,0.,climate.wind_velocity.y)
		_target_gust=0.
		_above=0.
	# Only horizontal wind belongs here. Vertical flow is owned by the lift solver.
	_target_air=air.slide(Vector3.UP).limit_length(20.)
	_ambient_sampled=true

func step(dt:float, v:Vector3, stick:Vector2, lift:float, boost:bool, dive:bool, landing:bool, ceiling:float)->Vector3:
	# Keep input and atmosphere constant inside the physics tick.
	_due-=dt
	var n:=clampi(ceili(dt*60.-.0001),1,6)
	for i in n:
		v=_advance(dt/n,v,stick,lift,boost,dive,landing,ceiling)
	return v

func _advance(dt:float,v:Vector3,stick:Vector2,lift:float,boost:bool,dive:bool,landing:bool,ceiling:float)->Vector3:
	elapsed+=dt
	boost_left=maxf(0.,boost_left-dt)
	recovering=maxf(0.,recovering-dt)
	var throttle:=clampf(-stick.y,0.,1.)
	var brake:=clampf(stick.y,0.,1.)
	var steer:=signf(stick.x)*smoothstep(.075,1.,absf(stick.x))
	var speed:=Vector2(v.x,v.z).length()
	var rate:=lerpf(1.8,.85,smoothstep(18.,65.,speed))
	turn_rate=lerpf(turn_rate,-steer*rate,1.-exp(-6.*dt))
	heading=wrapf(heading+turn_rate*dt,-PI,PI)
	var forward:=Vector3(-sin(heading),0.,-cos(heading))
	var right:=forward.cross(Vector3.UP)
	if _ambient_sampled:
		wind=wind.lerp(_target_air,1.-exp(-2.7*dt))
		gust=lerpf(gust,_target_gust,1.-exp(-3.4*dt))
	# The renderer already resolves the cloud deck. Fade buffeting, keep drift.
	var buffet:=gust*(1.-.88*_above)
	var air:=wind*(1.+buffet*.15*sin(2.6*elapsed))*smoothstep(0.,7.,agl)
	# Keep directional authority against a severe headwind during a climb.
	air+=forward*maxf(0.,-air.dot(forward)-8.)
	if landing: air*=smoothstep(1.,25.,agl)
	var crosswind:=air.dot(right)
	var relative:=v-air
	var longitudinal:=relative.dot(forward)
	var aim:=22.+throttle*12.+(13. if boost else 0.)
	var sink:=(-4.7 if unpowered else -1.85)-maxf(0.,19.-longitudinal)*.13-absf(bank)*1.2
	var response:=1.8
	var thrust:=17.
	# Start the pull-out before the remaining vertical travel consumes the margin.
	# A held dive must not repeatedly re-arm at the edge of the safety envelope.
	if not dive: _pull_lock=false
	var margin:=8.+maxf(0.,-v.y)*.17
	if dive and agl<=margin: _pull_lock=true
	if phase=="dive" and (not dive or _pull_lock): recovering=.85
	_land=landing
	_boost=false
	if landing:
		phase="flare" if agl<5. else "landing"
		aim=lerpf(.55,11.,smoothstep(.5,26.,agl))
		sink=-minf(31.,1.5+agl*.75)
		response=6.
		thrust=42.
	elif dive and not _pull_lock and recovering<=0.:
		phase="dive"
		aim=46.
		sink=-37.
		response=3.
	elif recovering>0. or (_pull_lock and agl<=8.):
		phase="recover"
		sink=clampf(8.+lift*12.,8.,20.)
		response=6.
		aim=maxf(aim,longitudinal*.93)
	elif lift>.05:
		phase="climb"
		sink=lerpf(2.,27.,lift)
		aim=16.+throttle*11.
		response=3.8
	elif takeoff and elapsed<.95:
		phase="takeoff"
		aim*=smoothstep(0.,.95,elapsed)
		sink=11.
		response=6.
	elif brake>.12:
		phase="brake"
		aim=lerpf(aim,5.,brake)
		thrust=31.
		sink=-3.3
	elif boost_left>0. or boost:
		phase="boost"
		sink=-.35
	elif elapsed<.32: phase="deploy"
	elif absf(turn_rate)>.42: phase="bank"
	else: phase="glide"
	_boost=phase=="boost" or (boost_left>0. and not landing)
	if boost_left>0. and not landing:
		aim=65.
		thrust=85.
	# Pitch trades height for forward speed. Air-relative drag bleeds surplus
	# gradually so release after a dive or tow never snaps to cruise speed.
	if not landing:
		aim+=clampf(-v.y*.31,-6.,11.)
		if aim<longitudinal and brake<.12: thrust=7.
	sink=minf(sink,maxf(0.,ceiling)*1.75)
	var vy:=v.y
	v.y=lerpf(v.y,sink,1.-exp(-response*dt))
	var demand:=clampf((v.y-vy)/(dt*62.)+absf(turn_rate)*speed*.011,-.7,1.)
	load_factor=lerpf(load_factor,demand,1.-exp(-7.*dt))
	var along:=move_toward(longitudinal,aim,thrust*dt)
	var slip:=relative.dot(right)*exp(-dt*(6. if landing else 3.9))
	v=forward*along+right*slip+air+Vector3.UP*v.y
	bank=lerpf(bank,clampf(turn_rate*.49-crosswind*.008,-.78,.78),1.-exp(-5.6*dt))
	grade=lerpf(grade,atan2(v.y,maxf(8.,speed)),1.-exp(-5.*dt))
	_zoom=lerpf(_zoom,smoothstep(17.,65.,measured.length()),1.-exp(-4.8*dt))
	return v.limit_length(78.)

func camera_basis(dt:float,calm:bool,orbit:=Vector2.ZERO) -> Basis:
	hold=maxf(0.,hold-dt)
	if hold<=0.: look=look.lerp(Vector2.ZERO,1.-exp(-3.4*dt))
	var f:=1.-exp(-8.*dt)
	lens_yaw=lerp_angle(lens_yaw,heading+look.x+orbit.x,f)
	lens_pitch=lerpf(lens_pitch,clampf(-.171+grade*.36+look.y+orbit.y,-1.19,.96),f)
	lens_roll=lerpf(lens_roll,0. if calm else bank*.16,1.-exp(-4.*dt))
	return Basis.from_euler(Vector3(lens_pitch,lens_yaw,lens_roll))

func arm(dt:float,aspect:float)->float:
	var ideal:=3.42+smoothstep(18.,62.,measured.length())*.54
	distance=lerpf(distance,ideal*clampf(1.52/aspect,1.,1.84),1.-exp(-6.*dt))
	return distance

# Maintain space above the courier for landmarks and approaching terrain.
# Both hosts still sweep this offset through their own collision solver.
func chase_offset(dt:float,aspect:float)->Vector3:
	_headroom=lerpf(_headroom,lerpf(.22,.48,smoothstep(2.,20.,agl)),1.-exp(-6.*dt))
	return Vector3(.09,_headroom,arm(dt,aspect))

func fov()->float:
	return 58.+_zoom*12.

func capture(frame:Dictionary):
	frame["flying"]=true
	frame["flight_phase"]=phase
	frame["bank_angle"]=bank
	frame["flight_grade"]=grade
	frame["wing_load"]=load_factor
	frame["buffet"]=gust*(1.-.88*_above)
	_notify()
	frame["agl"]=agl
	frame["wind"]=wind
	frame["velocity"]=measured
	frame["dash"]=boost_left>0.
