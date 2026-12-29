extends RefCounted
## Signed world coordinates in the chapter's XZ plane. One state per pooled
## actor: longitudinal position, speed, distance travelled, brake lamps
## (lateral avoidance in metres for walkers, dwell time for the visitor).
const GREEN := 0
const AMBER := 1
const RED := 2
const HALF := 20.
const WALK_WINDOW := 3.
const CAR_STOP := 13.5
const WALK_STOP := 10.5
const RADIUS := .438
const HISTORY := 256
const Visit = preload("res://native/aurelia_visit.gd")
var visit: Visit

func enable_visits():
	assert(state.size()>Visit.SLOT)
	visit = Visit.new()
	state[Visit.SLOT] = Vector4.ZERO
	turns[Visit.SLOT] = PI*.5

var state := PackedVector4Array()
var positions := PackedVector2Array()
var turns := PackedFloat64Array()
var old_turns := PackedFloat64Array()
var previous := PackedVector4Array()
var speeds := PackedFloat32Array()
var cursor := 0
var available := 0
var lights := ShaderMaterial.new()
var last_phase := -1

func _init(count: int):
	state.resize(count)
	speeds.resize(count)
	positions.resize(count)
	previous.resize(count*HISTORY)
	turns.resize(count)
	old_turns.resize(count*HISTORY)
	for i in count:
		var start := 23. + posmod(i*31+27,55)
		state[i] = Vector4(start if i%8<4 else -start,0,0,0)
	lights.shader = preload("res://native/aurelia_signals.gdshader")
	lights.set_shader_parameter("crossing_glyphs",preload("res://assets/aurelia_art/crossing_glyphs.svg"))

static func phase(time: float, vertical: bool) -> int:
	var t := fposmod(time+(0. if vertical else HALF),2.*HALF)
	if t < 14.: return GREEN
	if t < 17.: return AMBER
	return RED

static func walk_allowed(time: float, vertical: bool) -> bool:
	return fposmod(time+(0. if vertical else HALF),2.*HALF)<WALK_WINDOW

static func closed(x: float,z: float) -> bool:
	return z == -100. and (x == 0. or x == 100.)

func _signals(time: float):
	var code := phase(time,true)+4*phase(time,false)+16*int(walk_allowed(time,true))+32*int(walk_allowed(time,false))
	if code == last_phase: return
	last_phase = code
	lights.set_shader_parameter("signals",Vector4(phase(time,true),phase(time,false),
		float(walk_allowed(time,true)),float(walk_allowed(time,false))))

func advance(dt: float, time: float, player: Vector3, wet: bool, reverse: bool):
	_signals(time)
	var count := state.size()
	if reverse and available>0 and dt>0.:
		cursor = posmod(cursor-1,HISTORY)
		available -= 1
		for i in count:
			state[i] = previous[cursor*count+i]
			turns[i] = old_turns[cursor*count+i]
	for i in count:
		speeds[i] = state[i].y
		if visit and i==Visit.SLOT:
			positions[i] = visit.origin+visit.point(state[i].x)
			continue
		var vertical := i%4<2
		var direction := -1. if i%2==0 else 1.
		var along := player.z if vertical else player.x
		var across := player.x if vertical else player.z
		var side := direction*(-1. if vertical else 1.)
		var offset := side*(3.1*cos(turns[i]) if i%3==0 else 8.8)
		var origin := (floori(i/4.)%2)*100. + offset
		var lane := origin+200.*roundf((across-origin)/200.)
		var s := state[i]
		# A two-block period keeps the actor on the same signal phase.
		# Both sides of the wrap are outside the 94 m visible corridor.
		if absf(s.x-along)>100.:
			var next := s.x+200.*roundf((along-s.x)/200.)
			s.x = next
			s.y = 0.
			state[i] = s
		# A lane may have moved here from an ordinary intersection while
		# outside the pool. Never respawn it inside the archive buildings.
		var road := roundf(lane/100.)*100.
		var junction := roundf(s.x/100.)*100.
		var obstructed := closed(road,junction) if vertical else closed(junction,road)
		if obstructed and absf(s.x-junction)<18.:
			s.x = junction-direction*31.
			s.y = 0.
			turns[i] = 0.
			state[i] = s
		if vertical and is_equal_approx(lane,-8.8) and absf(s.x-26.)<6.:
			lane += 1.05*(1.-smoothstep(3.5,6.,absf(s.x-26.)))
		if i%3!=0: lane+=s.w
		positions[i] = Vector2(lane,s.x) if vertical else Vector2(s.x,lane)
	if reverse or dt<=0.: return
	# All decisions see the same position snapshot, independent of loop order.
	for i in count:
		old_turns[cursor*count+i] = turns[i]
		previous[cursor*count+i] = state[i]
		if visit and i==Visit.SLOT:
			visit.step(self,dt,player,wet)
		else:
			_step(i,dt,time,player,wet)
	cursor = (cursor+1)%HISTORY
	available = mini(available+1,HISTORY)
	for i in count:
		if visit and i==Visit.SLOT:
			positions[i] = visit.origin+visit.point(state[i].x)
		elif i%4<2: positions[i].y = state[i].x
		else: positions[i].x = state[i].x

func _step(i: int, dt: float, time: float, player: Vector3, wet: bool):
	var car := i%3==0
	var vertical := i%4<2
	var direction := -1. if i%2==0 else 1.
	var initial := direction
	var turning := turns[i]!=0. and turns[i]!=PI
	if turns[i]>=PI: direction = -direction
	var forward := Vector2(0,direction) if vertical else Vector2(direction,0)
	var s := state[i]
	var pos := positions[i]
	var road := roundf((pos.x if vertical else pos.y)/100.)*100.
	var gap := 100.
	var decel := (3.8 if wet else 5.2) if car else 3.
	var cruise := (6.8 if wet else 8.5) if car else 1.36+.072*(i%6)
	if not car and wet: cruise+=.24
	var stop := CAR_STOP if car else WALK_STOP
	var crossing := roundf(s.x/100.)*100.
	var to_center := (crossing-s.x)*direction
	var blocked := closed(road,crossing) if vertical else closed(crossing,road)
	# Once committed, finish the crossing during amber and the clearance phase.
	if turning or (blocked and to_center>0. and to_center<=23.):
		_turn(i,dt,initial,player)
		return
	if blocked and to_center>0.:
		cruise = minf(cruise,sqrt(2.8*2.8 + 2.*decel*(to_center-23.)))
	elif to_center>=stop-.01:
		var red := phase(time,vertical)!=GREEN if car else not walk_allowed(time,vertical)
		# A driver too close to brake on amber must clear the junction.
		if car and phase(time,vertical)==AMBER and s.y*s.y>2.*decel*(to_center-stop+.2):
			red = false
		if red: gap = maxf(0.,to_center-stop)
	# Once a walker has entered the crossing, speed up to clear the
	# conflicting lane before the other direction gets green.
	var side_step := 0.
	if not car and absf(to_center)<WALK_STOP-.01:
		var left := 2.*HALF-fposmod(time+(0. if vertical else HALF),2.*HALF)-HALF
		if left>0.: cruise = maxf(cruise,clampf((to_center+WALK_STOP)/maxf(left-2.,.1),1.4,2.94))
	if player.y<2.5:
		var delta := Vector2(player.x,player.z)-pos
		if not car and absf(to_center)>15.:
			var outward := signf((pos.x if vertical else pos.y)-road)
			var distance := delta.dot(forward)
			var offset := (delta.x if vertical else delta.y)+s.w
			# Only step away from the kerb, never into the next traffic lane.
			# At the stop shelter and above the station throat, wait instead.
			var shelter := vertical and is_equal_approx(road,0.) and absf(s.x-26.)<6.
			if not shelter and absf(offset)<.81 and distance> -1.35 and distance<4.4:
				side_step = outward*clampf(1.04+offset*outward,.42,1.29)
				side_step *= 1.-smoothstep(2.15,4.4,distance)
		if absf(delta.cross(forward))<(1.6 if car else .78) and delta.dot(forward)>0.:
			gap = minf(gap,maxf(0.,delta.dot(forward)-(3.35 if car else 1.05)))
	for j in positions.size():
		if i==j: continue
		var delta := positions[j]-pos
		var ahead := delta.dot(forward)
		if ahead<=0. or ahead>22.: continue
		var other_car := j%3==0
		var parallel := vertical==(j%4<2)
		var width := 1.12 if car else .38
		width += (1.12 if parallel else 2.3) if other_car else .38
		if absf(delta.cross(forward))>width: continue
		var clearance := (2.8 if car else .55)+((2.35 if parallel else 1.2) if other_car else .48)
		if car and other_car and parallel:
			# Snapshot speeds keep headway independent of iteration order.
			var closing := maxf(0.,s.y-speeds[j])
			clearance += minf(3.8,s.y*(.17 if wet else .11)+closing*.27)
		gap = minf(gap,maxf(0.,ahead-clearance))
	if gap<.0001: gap = 0.
	var target := minf(cruise,sqrt(2.*decel*gap))
	var speed := move_toward(s.y,target,dt*(decel if target<s.y else (2.6 if car else 2.)))
	var travel := minf(gap,speed*dt)
	if travel>=gap: speed = 0.
	var aux := float(speed<s.y-.001 or speed<.05)
	if not car: aux = move_toward(s.w,side_step,dt*.87)
	state[i] = Vector4(s.x+travel*direction,speed,s.z+travel,aux)

func _turn(i: int, dt: float, initial: float, player: Vector3):
	# Dead ends by the two archive towers. Cars follow a half circle between
	# lane centres. Walkers pivot in place rather than cutting across traffic.
	var s := state[i]
	var angle := turns[i]
	var end := PI if angle<PI else TAU
	if i%3!=0:
		turns[i] = fposmod(minf(end,angle+dt*4.),TAU)
		state[i] = Vector4(s.x,0.,s.z,0.)
		return
	var vertical := i%4<2
	var forward := Vector2(0,initial) if vertical else Vector2(initial,0)
	forward = forward.rotated(-angle)
	var speed := move_toward(s.y,2.8,dt*2.6)
	if player.y<2.5:
		var delta := Vector2(player.x,player.z)-positions[i]
		if delta.length()<3.6 and delta.dot(forward)>0.: speed = 0.
	# Project the other vehicle onto the turning body's tangent and normal.
	# A bicycle-centre distance misses the outside corner near the apex.
	for j in positions.size():
		if j==i: continue
		var delta := positions[j]-positions[i]
		var ahead := delta.dot(forward)
		if ahead<=0. or ahead>9.: continue
		var reach := .41
		var side := .41
		if j%3==0:
			var axis := (Vector2.DOWN if j%4<2 else Vector2.RIGHT).rotated(-turns[j])
			var c := absf(axis.dot(forward))
			var splay := absf(axis.cross(forward))
			reach = 2.29*c+1.13*splay
			side = 1.13*c+2.29*splay
		if absf(delta.cross(forward))<1.21+side:
			speed = minf(speed,sqrt(7.*maxf(0.,ahead-2.68-reach)))
	var next := minf(end,angle+speed*dt/3.1)
	var along := initial*3.1*(sin(next)-sin(angle))
	state[i] = Vector4(s.x+along,speed,s.z+(next-angle)*3.1,float(speed<.05))
	turns[i] = fposmod(next,TAU)
