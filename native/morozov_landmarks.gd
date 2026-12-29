extends RefCounted
## Local coordinates in metres. Keep the approach to every relay and the
## existing pedestrian axes open. No per-piece nodes, lights or timers.
const Kit = preload("res://native/architecture_mesh.gd")
const BASALT = Color("304353")
const BRASS = Color("ba8750")
const STEEL = Color("637987")
const IVORY = Color("d6cbb0")
const RED = Color("9b3b2b")
const TEAL = Color("376463")
const ICE = Color("deeaf1")
const BLUE = Color("3e637b")
const GOLD = Color("ffd795")
const SIGNAL = Color("ff4532")

static func build(parent: StaticBody3D, district: int, city):
	var m := Kit.new()
	var shade := Kit.new()
	m.lod_error = .082
	var at := Vector3.ZERO
	var label := ""
	match district:
		0:
			label = "NorthMarket"
			_market(m)
			shade.box(Vector3(21.5,6.,9.),Vector3(29.82,.51,5.),BASALT)
		3:
			label = "PortHoists"
			_harbour(m)
			for side in [-1.,1.]:
				shade.box(Vector3(18.*side,12.,-12.),Vector3(1.37,24.,.74),BASALT)
				shade.box(Vector3(18.*side,26.,-18.5),Vector3(1.34,.62,31.),BASALT)
		7:
			at = Vector3(23,0,21)
			label = "ControlTower"
			_airfield(m)
			shade.box(Vector3(0,11.,0),Vector3(4.2,22.,4.2),IVORY)
			shade.box(Vector3(0,24.,0),Vector3(9.1,4.2,9.1),IVORY)
			city._solid(parent,at+Vector3.UP*3.,Vector3(4.97,6.18,4.97))
		1:
			at = Vector3(21.5,0,9.95)
			label = "StationArcade"
			_station(m)
			shade.box(Vector3(0,6.,0),Vector3(29.8,.48,5.3),BASALT)
			shade.box(Vector3(0,7.66,0),Vector3(6.3,3.5,4.6),BASALT)
			for i in 6:
				city._solid(parent,at+Vector3(i*5.-12.5,2.93,0),Vector3(.49,6.1,.49))
		2,6:
			at = Vector3(24,0,12)
			label = "FoundryStacks" if district==2 else "HeatPlant"
			_stacks(m,district==6)
			for i in 3:
				var h := 36.+i*4.
				var p := Vector3((i-1)*9.,h*.5,0)
				shade.box(p,Vector3(2.94,h,2.94),BASALT)
				city._solid(parent,at+p,Vector3(3.16,h,3.16))
		4:
			at = Vector3(21.5,0,12)
			label = "WinterGarden"
			_garden(m)
			for i in 8:
				city._solid(parent,at+Vector3(-10.5+i*3.,4.5,0),Vector3(.76,9.,.76))
			shade.box(Vector3(0,9.78,0),Vector3(25.8,1.36,5.1),BASALT)
			shade.box(Vector3(0,11.53,0),Vector3(5.35,3.43,5.35),BASALT)
		5:
			at = Vector3(12,0,12)
			label = "TransmissionSpire"
			_spire(m)
			shade.box(Vector3(0,21,0),Vector3(3.09,42,3.09),BASALT)
			shade.box(Vector3(0,45,0),Vector3(10.1,4.46,10.1),BASALT)
			city._solid(parent,at+Vector3.UP*3.2,Vector3(5.47,6.55,5.47))
		_: return
	var node := Kit.place(parent,m.bake(),label,248.,shade.bake(true))
	node.position = at
	node.set_meta("district_relay",true)

# Slightly recessed panes between projecting courses. The same lathed
# profile can form a saucer, a chimney cap or the domed roof lantern.
static func _ring(m: Kit, y: float, h: float, r: float, r2: float, tint: Color, finish: int, n := 16):
	m.taper(Vector3.UP*y,h,r,r2,tint,finish,n)

static func _spire(m: Kit):
	_ring(m,-.1,1.24,3.72,3.55,BASALT,Kit.STONE,8)
	_ring(m,1.14,4.42,3.53,3.34,BLUE,Kit.GLASS,8)
	_ring(m,5.56,.46,3.34,4.,IVORY,Kit.STONE,8)
	_ring(m,6.02,.23,4.,3.91,ICE,Kit.SNOW,8)
	_ring(m,6.25,.42,3.91,2.35,BASALT,Kit.METAL,8)
	_ring(m,6.67,36.,1.82,1.14,STEEL,Kit.METAL,8)
	for i in 4:
		var basis := Basis(Vector3.UP,i*PI*.5)
		m.pose = Transform3D(basis,Vector3.ZERO)
		for sign_x in [-1.,1.]:
			var x: float = sign_x*1.38
			m.jamb(Vector3(x,3.1,3.16),Vector3(.21,5.68,.38),IVORY)
			m.beam(Vector3(x*1.33,6.28,1.84),Vector3(x*.67,43.,.93),.22,.28,IVORY)
		m.box(Vector3(0,4.67,3.25),Vector3(2.56,.72,.24),RED,Kit.PAINT)
		m.lettering("ЭФИР",Vector3(0,4.67,3.39),1.86,.47,GOLD)
		for j in 9:
			var w := 1.84-j*.1
			var y := 6.38+j*4.
			m.beam(Vector3(-w,y,w),Vector3(w-.1,y+4.,w-.1),.108,.11,RED if j%2 else IVORY)
			m.beam(Vector3(w,y,w),Vector3(-w+.1,y+4.,w-.1),.108,.11,STEEL)
			m.box(Vector3(0,y,w),Vector3(w*2.06,.18,.19),BASALT,Kit.METAL)
		if i%2==0:
			_dish(m,19.+i*6.)
		m.pose = Transform3D.IDENTITY
	# Cantilevered glazed control gallery and a second set of receiving rings.
	_ring(m,42.,1.63,1.68,5.89,RED,Kit.PAINT)
	_ring(m,43.63,.34,5.89,5.89,BASALT,Kit.METAL)
	_ring(m,43.97,2.39,5.35,5.76,BLUE,Kit.GLASS)
	_ring(m,46.36,.24,5.92,6.03,GOLD,Kit.LIGHT)
	_ring(m,46.6,.62,6.03,5.95,RED,Kit.PAINT)
	_ring(m,47.22,.78,5.95,1.13,ICE,Kit.SNOW)
	for i in 16:
		var dir := Vector3(sin((i+.5)*TAU/16.),0,cos((i+.5)*TAU/16.))
		m.beam(dir*5.36+Vector3.UP*43.96,dir*5.8+Vector3.UP*46.42,.13,.15,BASALT)
	for j in 6:
		_ring(m,48.+j*2.,2.,1.14-j*.16,.98-j*.16,RED if j%2 else IVORY,Kit.PAINT,8)
		if j in [0,2]: _ring(m,49.+j*2.,.27,3.12-j*.39,3.12-j*.39,STEEL,Kit.METAL)
	_ring(m,60.,3.9,.18,.09,STEEL,Kit.METAL,6)
	m.box(Vector3.UP*64.,Vector3(.37,.48,.37),SIGNAL,Kit.LIGHT)

static func _dish(m: Kit, height: float):
	var original := m.pose
	m.beam(Vector3(0,height,1.04),Vector3(0,height,3.07),.35,.36,BASALT)
	var centre := Vector3(0,height,3.)
	m.pose = original*Transform3D(Basis(Vector3.RIGHT,1.21),centre)
	for i in 3:
		var r := .12+i*.58
		var h := .2*r*r
		var step := .2*(r+.58)*(r+.58)-h
		_ring(m,h,step,r,r+.58,IVORY,Kit.PAINT)
		# Inner and outer faces have opposite winding.
		_ring(m,h+step+.05,-step,r+.58,r,ICE,Kit.STONE)
	m.fine_detail = true
	for i in 3:
		var a := i*TAU/3.
		m.beam(Vector3(cos(a)*1.84,.72,sin(a)*1.84),Vector3.UP*1.64,.058,.058,STEEL)
	_ring(m,1.59,.29,.19,.14,RED,Kit.PAINT,8)
	m.fine_detail = false
	m.pose = original

static func _station(m: Kit):
	for i in 6:
		var x := i*5.-12.5
		m.taper(Vector3(x,-.12,0),.87,.49,.39,BASALT,Kit.METAL)
		m.taper(Vector3(x,.75,0),4.23,.255,.192,TEAL,Kit.METAL)
		m.taper(Vector3(x,4.98,0),.5,.22,.54,BRASS,Kit.METAL)
		for s in [-1.,1.]:
			m.beam(Vector3(x,4.12,0),Vector3(x,5.85,2.45*s),.12,.19,TEAL)
			m.beam(Vector3(x,4.51,0),Vector3(x+2.06*s,5.81,0),.115,.15,TEAL)
		m.box(Vector3(x,5.74,0),Vector3(.22,.29,5.51),BASALT,Kit.METAL)
	for s in [-1.,1.]:
		var slope := Basis(Vector3.RIGHT,s*.205)
		m.box(Vector3(0,6.24,s*1.35),Vector3(29.87,.23,2.81),TEAL,Kit.METAL,slope)
		m.box(Vector3(0,6.43,s*1.35),Vector3(30.,.22,2.85),ICE,Kit.SNOW,slope)
		m.box(Vector3(0,5.84,s*2.7),Vector3(30.,.31,.15),TEAL,Kit.PAINT)
	for i in 5:
		var x := (i-2)*5.
		m.box(Vector3(x,5.74,0),Vector3(4.98,.26,.26),TEAL,Kit.METAL)
		m.box(Vector3(x,5.51,.16),Vector3(1.45,.11,.23),GOLD,Kit.LIGHT)
		for j in 8:
			var a := j*PI/8.
			var b := a+PI/8.
			m.beam(Vector3(x+2.33*cos(a),4.02+1.52*sin(a),0),Vector3(x+2.33*cos(b),4.02+1.52*sin(b),0),.147,.195,TEAL)
	m.box(Vector3(0,7.67,0),Vector3(6.47,3.52,4.32),IVORY,Kit.STONE)
	m.box(Vector3(0,9.43,0),Vector3(6.89,.45,4.75),TEAL,Kit.PAINT)
	m.box(Vector3(0,9.74,0),Vector3(7.,.25,4.9),ICE,Kit.SNOW)
	for i in 2:
		m.pose = Transform3D(Basis(Vector3.UP,i*PI),Vector3.ZERO)
		m.box(Vector3(0,5.25,2.61),Vector3(7.95,.94,.28),TEAL,Kit.PAINT)
		m.lettering("СТАРЫЙ ВОКЗАЛ",Vector3(0,5.27,2.78),7.27,.52,GOLD)
		for x in [-2.45,2.45]:
			m.jamb(Vector3(x,7.93,2.23),Vector3(.86,2.31,.26),BASALT,Kit.METAL)
			m.fine_detail = true
			for j in 6: m.box(Vector3(x,7.22+.26*j,2.38),Vector3(.79,.082,.15),TEAL,Kit.METAL)
			m.fine_detail = false
		_clock(m)
	m.pose = Transform3D.IDENTITY

static func _clock(m: Kit):
	# Fixed at the time of the recorded interruption at the northern relay.
	var pose := m.pose
	m.pose = pose*Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,7.94,2.17))
	_ring(m,0.,.25,1.41,1.36,BRASS,Kit.METAL,24)
	_ring(m,.25,.018,1.34,.01,IVORY,Kit.STONE,24)
	m.pose = pose.translated_local(Vector3(0,7.94,2.46))
	for i in 12:
		var a := i*PI/6.
		var dir := Vector3(sin(a),cos(a),0)
		m.beam(dir*.98,dir*1.22,.077,.055,BASALT)
	for hand in [Vector2(10.+37./60.,.73),Vector2(37./5.,1.05)]:
		var angle: float = hand.x*TAU/12.
		var dir := Vector3(sin(angle),cos(angle),0)
		m.beam(-.19*dir,hand.y*dir,.084,.085,RED)
	m.pose = pose

static func _garden(m: Kit):
	for i in 8:
		var x := -10.5+i*3.
		m.taper(Vector3(x,-.14,0),.83,.72,.61,STEEL)
		m.taper(Vector3(x,.69,0),8.19,.49,.38,IVORY,Kit.STONE,12)
		m.taper(Vector3(x,8.88,0),.67,.46,.84,IVORY)
		m.box(Vector3(x,9.03,0),Vector3(1.54,.22,4.46),BRASS,Kit.METAL)
	m.box(Vector3(0,9.64,0),Vector3(25.7,.62,4.91),IVORY)
	m.box(Vector3(0,10.,0),Vector3(26.,.28,5.28),TEAL,Kit.METAL)
	m.box(Vector3(0,10.24,0),Vector3(26.1,.24,5.4),ICE,Kit.SNOW)
	for i in 6:
		var a := i*PI/12.
		var b := (i+1)*PI/12.
		_ring(m,10.35+3.53*sin(a),3.53*(sin(b)-sin(a)),3.44*cos(a),maxf(.16,3.44*cos(b)),BLUE,Kit.GLASS)
		for j in 12:
			var dir := Vector3(sin(j*TAU/12.),0,cos(j*TAU/12.))
			m.beam(dir*3.46*cos(a)+Vector3.UP*(10.35+3.53*sin(a)),dir*3.46*cos(b)+Vector3.UP*(10.35+3.53*sin(b)),.11,.12,BRASS)
	_ring(m,13.81,.52,.44,.36,TEAL,Kit.METAL)
	m.lettering("АКАДЕМИЯ",Vector3(0,9.63,2.48),6.7,.43,BASALT,Kit.PAINT)

static func _stacks(m: Kit, plant: bool):
	for i in 3:
		var h := 36.+4.*i
		m.pose = Transform3D(Basis.IDENTITY,Vector3(9.*(i-1),0,0))
		for j in 9:
			var r := 1.96-.096*j
			var colour := (RED if j%2 else IVORY) if plant else (Color("815344") if j<6 else BASALT)
			_ring(m,j*h/9.,h/9.,r,r-.096,colour,Kit.PAINT,12)
			_ring(m,j*h/9.,.13,r+.035,r+.035,STEEL,Kit.OXIDE,12)
		_ring(m,h,.25,1.21,1.24,BASALT,Kit.METAL,12)
		_ring(m,h+.25,-1.5,1.08,1.,BASALT,Kit.METAL,12)
		_ring(m,h+.25,.02,1.24,1.08,ICE,Kit.SNOW,12)
		for k in 2:
			var y := (k+1)*h*.39
			_ring(m,y,.24,2.27,2.27,STEEL,Kit.METAL)
			_ring(m,y+.24,.05,2.27,1.2,ICE,Kit.SNOW)
			_ring(m,y+1.12,.077,2.19,2.19,RED,Kit.METAL)
			for j in 8:
				var a := j*PI*.25
				m.box(Vector3(2.18*sin(a),y+.72,2.18*cos(a)),Vector3(.065,.89,.065),STEEL,Kit.OXIDE)
		m.box(Vector3(0,h+.45,1.12),Vector3(.21,.26,.21),SIGNAL,Kit.LIGHT)
	m.pose = Transform3D.IDENTITY
	for z in [-.45,.45]:
		m.beam(Vector3(-9.,6.12,z),Vector3(9.,6.12,z),.5,.5,RED if plant else STEEL,Kit.OXIDE)

static func _harbour(m: Kit):
	# Two independent hoists, triangular lattice booms with counterweights.
	for side in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,side*.083),Vector3(18.*side,0,-12))
		for s in [-1.,1.]:
			m.beam(Vector3(1.68*s,0,0),Vector3(.76*s,24.,0),.46,.56,BRASS)
			m.box(Vector3(1.68*s,.47,0),Vector3(1.37,1.08,2.74),BASALT)
		for j in 8:
			var x := 1.68-j*.115
			var parity := 1. if j%2 else -1.
			m.beam(Vector3(x*parity,j*3.,0),Vector3(-(x-.115)*parity,j*3.+3.,0),.23,.29,BRASS)
		m.box(Vector3(0,23.55,0),Vector3(3.57,.76,4.78),STEEL,Kit.OXIDE)
		m.box(Vector3(0,24.65,-1.7),Vector3(2.47,1.57,2.55),BLUE,Kit.GLASS)
		m.box(Vector3(0,25.49,-1.7),Vector3(2.72,.18,2.72),ICE,Kit.SNOW)
		m.box(Vector3(0,24.28,8.),Vector3(2.3,3.1,3.72),BASALT)
		for s in [-1.,1.]:
			m.box(Vector3(s*.87,25.75,-6.51),Vector3(.19,.25,32.),BRASS,Kit.PAINT)
			for j in 8:
				m.beam(Vector3(s*.87,25.75,9.5-j*4.),Vector3(0,27.74,7.5-j*4.),.16,.16,BRASS)
				m.beam(Vector3(0,27.74,7.5-j*4.),Vector3(s*.87,25.75,5.5-j*4.),.16,.16,BRASS)
			m.box(Vector3(s*.38,19.88,-19.),Vector3(.068,12.,.068),BASALT,Kit.METAL)
		m.box(Vector3(0,27.74,-6.51),Vector3(.26,.23,32.),BRASS)
		m.box(Vector3(0,13.97,-19.),Vector3(3.25,.53,1.95),RED,Kit.PAINT)
	m.pose = Transform3D.IDENTITY

static func _airfield(m: Kit):
	_ring(m,-.14,1.63,3.34,3.14,STEEL,Kit.METAL,8)
	_ring(m,1.49,19.,2.69,1.92,IVORY,Kit.STONE,8)
	_ring(m,20.49,1.68,1.92,5.44,BASALT,Kit.METAL,8)
	_ring(m,22.17,.58,5.44,5.44,RED,Kit.PAINT,8)
	_ring(m,22.75,3.28,4.39,5.48,BLUE,Kit.GLASS,8)
	_ring(m,26.03,.76,5.79,5.84,IVORY,Kit.STONE,8)
	_ring(m,26.79,.15,5.84,.32,ICE,Kit.SNOW,8)
	for j in 8:
		var dir := Vector3(cos((j+.5)*TAU/8.),0,sin((j+.5)*TAU/8.))
		m.beam(dir*4.43+Vector3.UP*22.73,dir*5.52+Vector3.UP*26.11,.21,.18,IVORY)
		m.beam(dir*1.95+Vector3.UP*20.,dir*2.72+Vector3.UP, .28,.22,STEEL)
	_ring(m,26.92,3.21,.28,.17,BASALT,Kit.METAL)
	m.box(Vector3.UP*30.,Vector3(6.4,.49,.48),RED,Kit.PAINT)
	m.box(Vector3.UP*30.41,Vector3(.26,.29,.26),SIGNAL,Kit.LIGHT)
	m.box(Vector3(0,3.1,2.39),Vector3(2.13,3.18,.12),TEAL,Kit.PAINT)
	m.lettering("07",Vector3(0,3.14,2.51),1.74,1.31,ICE,Kit.PAINT)

static func _market(m: Kit):
	# Suspended glazing and curved truss ends on the existing open colonnade.
	for j in 6:
		var x := 9.+5.*j
		for sign_z in [-1.,1.]:
			m.beam(Vector3(x,4.04,10.),Vector3(x,5.81,9.+2.24*sign_z),.128,.17,TEAL)
		m.box(Vector3(x,5.62,9.),Vector3(.23,.29,4.95),BASALT,Kit.METAL)
		m.box(Vector3(x,5.44,10.7),Vector3(.93,.09,.24),GOLD,Kit.LIGHT)
	for j in 5:
		var x := 11.5+j*5.
		m.box(Vector3(x,5.19,11.32),Vector3(4.96,.92,.12),BLUE,Kit.GLASS)
		for k in 5:
			m.jamb(Vector3(x+k-2.,5.19,11.43),Vector3(.071,1.06,.15),IVORY)
	m.box(Vector3(21.5,4.64,11.38),Vector3(29.92,.14,.24),TEAL,Kit.METAL)
	m.box(Vector3(21.5,6.32,9.),Vector3(30.18,.19,5.22),ICE,Kit.SNOW)
	m.box(Vector3(21.5,5.19,11.55),Vector3(7.51,.93,.18),TEAL,Kit.PAINT)
	m.lettering("СЕВЕРНЫЙ",Vector3(21.5,5.2,11.66),6.47,.66,GOLD)
