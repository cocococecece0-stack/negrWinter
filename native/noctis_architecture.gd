extends RefCounted
## Stone ribs follow the existing pier line. Nothing added to either walk mask.
const Guilds = preload("res://native/urban_art/guilds.gd")
const Kit = preload("res://native/noctis_masonry.gd")
const INK = Color("322c47")
const ROCK = Color("696385")
const CHALK = Color("92879e")
const GOLD = Color("977548")
const FIRE = Color("ffc677")

# Continuous arch: four exposed faces per segment, no buried box ends.
# The inlaid bands share the supporting stone and need only the front face.
static func _rib(m: Kit, at: Vector3, span: float, rise: float, width: float, depth: float, color: Color, kind: int, steps := 7):
	var back := Vector3.FORWARD*depth
	var front := at-back*.5
	for side in [-1.,1.]:
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for i in range(steps+1):
			var t := float(i if side<0 else steps-i)/steps
			var offset := maxf(.35*span,(rise*rise-span*span)/(2.*span))
			var axis := span*(span+2.*offset)
			var x := sqrt(maxf(0.,pow(span+offset,2)-axis*t*t))-offset
			var p := Vector3(side*x,t*rise,0)
			var n := Vector3(side*(x+offset),t*axis/rise,0).normalized()
			if is_equal_approx(t,1.): n = Vector3.UP*1.14
			var c := front+p-n*width*.5
			var d := front+p+n*width*.5
			if i>0:
				m.face(a,b,c,d,color.lerp(Kit.BONE,.13) if kind==Kit.STONE and i%2 else color,kind)
				if kind==Kit.STONE and steps>=5:
					var save := m.fine_detail
					m.fine_detail = true
					var lip := Vector3.BACK*width*.076
					m.face(b,c,c.lerp(d,.14)+lip,b.lerp(a,.14)+lip,Kit.BONE,kind)
					m.strip(a+lip*.28,b+lip*.28,width*.042,Vector3.BACK,Kit.BASALT,kind)
					m.fine_detail = save
				if depth>.4:
					m.face(d+back,c+back,b+back,a+back,color,kind)
					m.face(a,d,d+back,a+back,color,kind)
					m.face(c,b,b+back,c+back,color,kind)
			a = d
			b = c

static func _lanterns(m: Kit, body: Node3D):
	var poses: Array[Transform3D] = []
	# Chains terminate inside existing piers. The lowest finial clears the player.
	for z in [5.,16.,27.]:
		for side in [-1.,1.]:
			var hook := Vector3(side*5.25,5.47,z)
			m.beam(Vector3(0,5.1,z),hook,.052,.052,GOLD)
			m.beam(hook,Vector3(side*10.5,6.5,z),.052,.052,GOLD)
			m.beam(Vector3(side*10.5,6.5,z),Vector3(side*15.8,8.6,z),.052,.052,GOLD)
			m.taper(hook-Vector3.UP*.68,.68,.021,.029,INK,Kit.METAL,6)
			poses.append(Transform3D(Basis.from_scale(Vector3.ONE*1.18),hook-Vector3.UP*1.78))
	preload("res://assets/noctis/kit.gd").place(body,"PR_Vesper","NaveLights",poses,20.,99.)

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
	m.lod_error = .13
	var shadow := Kit.new()
	for side in [-1.,1.]:
		for j in 4:
			var foot := Vector3(17.*side,0,5.+11.*j)
			var h := preload("res://native/horizon/parcel.gd").pier(index,side,j).extent.y
			m.fine_detail = true
			for z in [-1.82,1.82]:
				var shaft := foot+Vector3(-1.45*side,0,z)
				m.taper(shaft,h,.48,.32,ROCK)
				m.taper(shaft,1.34,.86,.52,INK)
				for y in [1.33,5.6,h-.32]:
					m.taper(shaft+Vector3.UP*y,.24,.58,.51,GOLD,Kit.METAL)
				m.taper(shaft+Vector3.UP*h,3.7,.45,.02,CHALK)
			m.fine_detail = false
			m.taper(foot+Vector3.UP*(h-.7),1.,2.39,2.88,ROCK)
			m.taper(foot+Vector3.UP*(h+.3),.32,2.91,2.63,GOLD,Kit.METAL)
			Guilds.pier(m,shadow,foot+Vector3.UP*(h+.62),index,posmod(j+int(side>0.)+index,3))
			var inverted := foot+Vector3(side*17.,17.,0)
			m.taper(inverted,19.,.04,6.45,INK)
			m.taper(inverted+Vector3.UP*18.,.43,6.12,6.64,GOLD,Kit.METAL)
			m.taper(inverted+Vector3.UP*18.43,3.,6.64,.02,ROCK)
		m.pose = Transform3D(Basis(Vector3.UP,-PI*.5*side),Vector3(17.*side,0,0))
		shadow.pose = m.pose
		for j in 3:
			var at := Vector3((10.5+11.*j)*side,5.8,0)
			var rise: float = [6.42+.38*int(j==1),7.14+.63*int(j==1),6.28+.51*j][index]
			var width: float = [.81,1.04,.94][index]
			_rib(m,at,4.31,rise,width,2.61,ROCK,Kit.STONE,7)
			Guilds.haunch(m,at,index,j)
			_rib(shadow,at,4.31,rise,width,2.61,ROCK,Kit.STONE,3)
			m.fine_detail = true
			_rib(m,at+Vector3.BACK*1.29,4.3,rise+.05,.22,.32,GOLD,Kit.METAL)
			_rib(m,at+Vector3.BACK*1.37,3.89,rise-.7,.11,.19,CHALK,Kit.STONE)
			if index==0 and j!=1:
				m.taper(at+Vector3.UP*4.87,1.6,.075,.53,GOLD,Kit.METAL)
				m.taper(at+Vector3.UP*4.,.87,.01,.28,FIRE,Kit.LIGHT)
			m.fine_detail = false
			_tracery(m,index,j,at)
			m.fine_detail = false
		m.pose = Transform3D.IDENTITY
		shadow.pose = Transform3D.IDENTITY
	m.fine_detail = true
	_lanterns(m,body)
	m.fine_detail = false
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
		# Low central saddle behind the rose, stepped choir and a split ridge.
		match index:
			0: h += absf(j-6)*2.4
			1: h += (6.-absf(j-6))*4.2
			2: h += 22. if j in [2,3,9,10] else -4.
		var r := 2.4+posmod(3*j+index,4)
		var foot := Vector3(7.*(j-6),-13.,-54.-posmod(13*j+index*7,34))
		m.taper(foot-Vector3.UP*18.,18.,.05,r,INK,Kit.STONE,6)
		m.taper(foot,h+10.,r,r*.81,ROCK if j%2 else INK)
		var crown := foot+Vector3.UP*(h+10.)
		# Keep all 13 suspended foundations and window slits. Redistribute
		# the same two roof courses into broad hips, bell drums or clefts.
		var flare: float = [1.19,1.06,1.26][index]
		var shoulder: float = [1.07,1.86,.67][index]
		m.taper(crown,shoulder,r*.9,r*flare,Kit.BRONZE if index!=1 else ROCK,Kit.METAL if index!=1 else Kit.STONE,6)
		var rise := r*(2.1+posmod(j+index,4))+.83-shoulder
		var head := crown+Vector3.UP*shoulder
		if index==2 and j%2:
			for hand in [-1.,1.]:
				m.taper(head+Vector3.RIGHT*r*.43*hand,rise*(.76+hand*.24),r*.64,.074,INK,Kit.ROOF,5)
		else:
			var skirt: float = rise*[.21,.51,.67][index]
			var neck: float = r*[.37,.81,.49][index]
			var offset := r*(.34 if j%2 else -.27) if index==2 else 0.
			var apex := head+Vector3(offset,skirt,0.)
			for k in 6:
				var a := (k+.5)*PI/3.
				var b := a+PI/3.
				var u := Vector3(cos(a),0,sin(a))
				var v := Vector3(cos(b),0,sin(b))
				m.face(head+u*r*flare,apex+u*neck,apex+v*neck,head+v*r*flare,
						ROCK if index==1 and k%2==0 else INK,Kit.STONE if index==1 else Kit.ROOF)
			m.taper(apex,rise-skirt,neck,.081,ROCK if j%2 else INK,Kit.ROOF,6)
		for k in [-1.,0.,1.]:
			# Follow the sloped face even on the shortest towers.
			var slope := r*.19*cos(PI/8.)/(h+10.)
			var slit := crown+Vector3(r*.27*k,-3.4,r*.81*cos(PI/8.)+3.4*slope+.028)
			var x := Vector3.RIGHT*.12
			var y := Vector3(0.,1.,-slope)*(1.65-absf(k)*.5)
			m.face(slit-x-y,slit+x-y,slit+x+y,slit-x+y,Color("cc813e"),Kit.LIGHT)
	Kit.place(body,m.bake(),"HangingCitadel",0.)

static func workshop(body: Node3D, guild: int):
	var m := Kit.new()
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,79.53))
	for side in [-1.,1.]:
		for j in 3:
			var x: float = side*(4.36+3.*j)
			m.lancet(Vector3(x,.98,.023),2.15,6.33,Kit.PANES[guild])
			m.buttress(Vector3(x+side*1.48,0,-.12),8.06)
		m.taper(Vector3(side*3.13,0,.25),8.,.45,.34,GOLD,Kit.METAL)
	_rib(m,Vector3(0,5.48,.23),3.15,3.74,.54,.69,ROCK,Kit.STONE)
	_rib(m,Vector3(0,5.48,.61),3.16,3.78,.11,.22,GOLD,Kit.METAL)
	Guilds.portal(m,guild)
	# The outer return walls and rear have different bay counts.
	for edge: int in [-1,0,1]:
		m.pose = Transform3D(Basis(Vector3.UP,PI*.5*edge),Vector3(edge*12.024,0,89. if edge else 98.27))
		var bays := 4 if edge else 5
		for level: float in [.52,7.49,7.91]:
			m.box(Vector3(0,level,.044),Vector3(18. if edge else 24.,.29,.28),Kit.ASHLAR)
		for j in bays:
			var x := (j-(bays-1)*.5)*4.42
			m.lancet(Vector3(x,.94,0),2.32,6.03,Kit.PANES[(j+guild)%3])
			if j>0: m.buttress(Vector3(x-2.21,0,0),7.97)
	for side in [-1.,1.]:
		preload("res://native/living/bay.gd").fit(body,Vector3(side*7.36,1.,79.235),6+(guild+int(side>0))%2,Vector3(.88,1.35,.83),PI)
	Kit.place(body,m.bake(),"LanternHall",108.)

# Heraldry sits in the reveal above each arch, in the court's inward frame.
# The broken rings in the rift intentionally terminate on different ribs.
static func _tracery(m: Kit, index: int, bay: int, at: Vector3):
	var centre := at+Vector3(0,4.31,1.42)
	match index:
		0:
			if bay==1:
				m.rose(centre,1.43,Color("6988b0"),8)
			else:
				_rib(m,at+Vector3(0,1.18,1.43),2.55,4.64,.16,.21,CHALK,Kit.METAL,5)
				for hand in [-1.,1.]:
					m.strip(centre+Vector3(hand*2.55,-3.14,0),centre+Vector3(hand*3.68,-3.14,0),.15,Vector3.BACK,GOLD)
		1:
			if bay==1:
				m.wheel(centre,1.62,.19,GOLD,Kit.METAL,20)
				m.wheel(centre,1.39,.06,CHALK,Kit.STONE,20)
				for i in 12:
					var spoke := m.radial(i*PI/6.)
					m.strip(centre+spoke*1.06,centre+spoke*1.32,.118,Vector3.BACK,CHALK)
				m.strip(centre,centre+Vector3(.39,.76,0),.13,Vector3.BACK,GOLD)
				m.strip(centre,centre+Vector3(-.94,.41,0),.086,Vector3.BACK,GOLD)
			else:
				# Flared hanging bells, with yokes supported on the arch springings.
				m.beam(centre+Vector3(-2.87,.46,0),centre+Vector3(2.87,.46,0),.18,.21,INK)
				m.taper(centre-Vector3.UP*1.18,.79,1.03,.578,GOLD,Kit.METAL,8)
				m.taper(centre-Vector3.UP*.39,.91,.578,.39,GOLD,Kit.METAL,8)
				m.taper(centre-Vector3.UP*1.62,.49,.096,.21,CHALK,Kit.METAL,6)
		2:
			for k in 2:
				m.wheel(centre+Vector3.BACK*.14*k,1.86-.59*k,.21 if k==0 else .086,
					CHALK if k==0 else GOLD,Kit.STONE if k==0 else Kit.METAL,12,4.48,1.58*bay-2.26*k)
			var diagonal := Vector3(1.76 if bay%2 else -1.76,1.98,0)
			m.beam(centre-diagonal*1.43,centre+diagonal,.238,.278,INK)
			m.strip(centre-diagonal*1.38+Vector3.BACK*.15,centre+diagonal+Vector3.BACK*.15,.067,Vector3.BACK,Color("88adce"),Kit.LIGHT)
