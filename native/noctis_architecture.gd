extends RefCounted
## Stone ribs follow the existing pier line. Nothing added to either walk mask.
const Kit = preload("res://native/architecture_mesh.gd")
const INK = Color("322c47")
const ROCK = Color("696385")
const CHALK = Color("92879e")
const GOLD = Color("d7a35c")
const FIRE = Color("ffc677")

# Quadratic half arches, vertical at the springing, pointed at the apex.
static func _rib(m: Kit, at: Vector3, span: float, rise: float, width: float, depth: float, color: Color, kind: int, steps := 8):
	for side in [-1.,1.]:
		var prev := at+Vector3(side*span,0,0)
		for i in range(1,steps+1):
			var t := float(i)/steps
			var next := at+Vector3(side*span*(1.-t*t),t*rise,0)
			var overlap := (next-prev).normalized()*width*.12
			m.beam(prev-overlap,next+overlap,width,depth,color,kind)
			prev = next

static func _gate(m: Kit, at: Vector3):
	for side in [-1.,1.]:
		var foot := at+Vector3(side*3.,0,.86)
		m.taper(foot,6.,.51,.29,ROCK)
		for y in [.25,.63,4.95,5.67]:
			m.taper(foot+Vector3.UP*y,.22,.62,.53,GOLD,Kit.METAL)
		m.taper(foot+Vector3.UP*6.,2.5,.43,.02,GOLD,Kit.METAL)
	_rib(m,at+Vector3.UP*5.2,3.04,4.32,.82,1.62,ROCK,Kit.STONE)
	_rib(m,at+Vector3(0,5.2,.83),3.29,4.68,.18,.23,GOLD,Kit.METAL)
	_rib(m,at+Vector3(0,5.2,.84),2.69,3.97,.12,.19,FIRE,Kit.LIGHT)
	for side in [-1.,1.]:
		m.beam(at+Vector3(0,9.82,.98),at+Vector3(side*.75,8.99,.98),.15,.19,GOLD)
		m.beam(at+Vector3(0,8.15,.98),at+Vector3(side*.75,8.99,.98),.15,.19,GOLD)

static func court(body: Node3D, index: int):
	var m := Kit.new()
	var shadow := Kit.new()
	for side in [-1.,1.]:
		for j in 4:
			var foot := Vector3(17.*side,0,5.+11.*j)
			var h := 12.+(j+index*2)%4*5.
			for z in [-1.82,1.82]:
				var shaft := foot+Vector3(-1.45*side,0,z)
				m.taper(shaft,h,.48,.32,ROCK)
				m.taper(shaft,1.34,.86,.52,INK)
				for y in [1.33,5.6,h-.32]:
					m.taper(shaft+Vector3.UP*y,.24,.58,.51,GOLD,Kit.METAL)
				m.taper(shaft+Vector3.UP*h,3.7,.45,.02,CHALK)
			m.taper(foot+Vector3.UP*(h-.7),1.,2.39,2.88,ROCK)
			m.taper(foot+Vector3.UP*(h+.3),.32,2.91,2.63,GOLD,Kit.METAL)
			m.taper(foot+Vector3.UP*(h+.62),6.8,2.64,.08,INK)
			shadow.taper(foot+Vector3.UP*h,7.42,2.74,.08,INK)
			m.taper(foot+Vector3.UP*(h+7.42),1.3,.13,.01,GOLD,Kit.METAL)
			var inverted := foot+Vector3(side*17.,17.,0)
			m.taper(inverted,19.,.04,6.45,INK)
			m.taper(inverted+Vector3.UP*18.,.43,6.12,6.64,GOLD,Kit.METAL)
			m.taper(inverted+Vector3.UP*18.43,3.,6.64,.02,ROCK)
		m.pose = Transform3D(Basis(Vector3.UP,-PI*.5*side),Vector3(17.*side,0,0))
		shadow.pose = m.pose
		for j in 3:
			var at := Vector3((10.5+11.*j)*side,5.8,0)
			_rib(m,at,4.31,6.8,.87,2.61,ROCK,Kit.STONE)
			_rib(shadow,at,4.31,6.8,.87,2.61,ROCK,Kit.STONE,4)
			_rib(m,at+Vector3.BACK*1.29,4.3,6.85,.22,.32,GOLD,Kit.METAL)
			_rib(m,at+Vector3.BACK*1.37,3.89,6.1,.11,.19,CHALK,Kit.STONE)
			m.taper(at+Vector3.UP*4.87,1.6,.075,.53,GOLD,Kit.METAL)
			m.taper(at+Vector3.UP*4.,.87,.01,.28,FIRE,Kit.LIGHT)
		m.pose = Transform3D.IDENTITY
		shadow.pose = Transform3D.IDENTITY
	_gate(m,Vector3(0,0,-31))
	_rib(shadow,Vector3(0,5.2,-31),3.04,4.32,.82,1.62,ROCK,Kit.STONE,4)
	if index>0:
		m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,38))
		_gate(m,Vector3.ZERO)
		_rib(shadow,Vector3(0,5.2,38),3.04,4.32,.82,1.62,ROCK,Kit.STONE,4)
	Kit.place(body,m.bake(),"CourtArcades",188.,shadow.bake(true))
	_skyline(body,index)

static func _skyline(body: Node3D, index: int):
	# Beyond the chasm, suspended silhouettes frame the path through the gate.
	# Keep the distant cluster out of the two directional shadow cascades.
	var m := Kit.new()
	for j in 13:
		var h := 9.+posmod(17*j+index*5,31)
		var r := 2.4+posmod(3*j+index,4)
		var foot := Vector3(7.*(j-6),-13.,-54.-posmod(13*j+index*7,34))
		m.taper(foot-Vector3.UP*18.,18.,.05,r,INK)
		m.taper(foot,h+10.,r,r*.81,ROCK if j%2 else INK)
		var crown := foot+Vector3.UP*(h+10.)
		m.taper(crown,.83,r,r*1.12,GOLD,Kit.METAL)
		m.taper(crown+Vector3.UP*.83,r*3.4,r*1.13,.02,INK)
		for k in [-1.,0.,1.]:
			var slit := crown+Vector3(r*.36*k,-3.4,r*.76)
			m.box(slit,Vector3(.24,3.3-absf(k),.16),Color("cc813e"),Kit.LIGHT)
	Kit.place(body,m.bake(),"HangingCitadel",215.)

static func workshop(body: Node3D):
	var m := Kit.new()
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,79.53))
	for side in [-1.,1.]:
		for j in 3:
			var x: float = side*(4.36+3.*j)
			m.box(Vector3(x,3.52,.05),Vector3(2.27,4.8,.23),INK)
			for k in [-1.,0.,1.]:
				m.box(Vector3(x+k*.56,3.46,.21),Vector3(.24,3.27,.15),Color("ab723a"),Kit.LIGHT)
			_rib(m,Vector3(x,4.84,.29),1.18,2.11,.22,.43,CHALK,Kit.STONE)
			m.taper(Vector3(x+side*1.34,0,.29),7.94,.32,.19,ROCK)
		m.taper(Vector3(side*3.13,0,.25),8.,.45,.34,GOLD,Kit.METAL)
	_rib(m,Vector3(0,5.48,.23),3.15,3.74,.54,.69,ROCK,Kit.STONE)
	_rib(m,Vector3(0,5.48,.61),3.16,3.78,.11,.22,GOLD,Kit.METAL)
	Kit.place(body,m.bake(),"LanternHall",108.)
