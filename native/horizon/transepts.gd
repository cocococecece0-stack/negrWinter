extends RefCounted
## The three southern portals are read from the entry to each nave. All
## springings are set in the last solid pier pair. Leave the 38 m reverse
## portal and the east-west crossings completely clear, including the seal.
const M = preload("res://native/noctis_masonry.gd")
const Arc = preload("res://native/noctis_architecture.gd")
const Plan = preload("res://native/horizon/parcel.gd")

static func course(m: M, court: int, far: bool):
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,38.))
	for side: int in [-1,1]:
		var pier := Plan.pier(court,-side,3)
		var spring := Vector3(16.*side,minf(11.8,pier.extent.y-.7),0.)
		# Splayed voussoirs from the pier, a recessed reveal and a high tabernacle.
		var rise := [14.85,19.4,22.55][court] as float
		if court==2 and side>0: rise -= 6.45
		var seat := Vector3(9.1*side,rise,0)
		m.beam(spring,seat,1.28,2.14,M.SLATE,M.STONE)
		m.beam(spring-Vector3.UP*2.6,seat-Vector3.UP*.58,.53,1.51,M.ASHLAR,M.STONE)
		m.taper(seat-Vector3.UP*.96,1.34,1.65,1.19,M.ASHLAR,M.STONE,6)
		var shaft := 4.65 if court==0 else (9.4 if court==1 else 6.4+side*2.2)
		m.taper(seat,shaft,1.19,.97,M.SLATE,M.STONE,6)
		if far: m.taper(seat+Vector3.UP*shaft,5.1,1.35,.03,M.BASALT,M.STONE,5)
		else:
			m.pinnacle(seat+Vector3.UP*shaft,1.35,5.)
			m.lancet(seat+Vector3(0,.38,1.06),.83,shaft-.62,M.PANES[court])
			for i in 3:
				var p := spring.lerp(seat,(i+1.)*.25)
				m.taper(p,.78+i*.35,.38,.015,M.BONE,M.STONE,5)
			m.beam(spring+Vector3.BACK,seat+Vector3.BACK,.18,.32,M.BRASS)
		if court==2:
			# The split keystones are corbelled from opposite sides, not
			# freestanding curtain walls across the broken street.
			var tip := Vector3(side*2.52,rise+5.,0)
			m.beam(seat,tip,1.06,1.89,M.SLATE,M.STONE)
			m.beam(seat+Vector3.UP*3.41,tip,.51,.77,M.BRONZE)
			m.taper(tip-Vector3.UP*3.,3.4,.07,.93,M.ASHLAR,M.STONE,5)
			m.taper(tip+Vector3.UP*.4,4.,.84,.04,M.BASALT,M.STONE,5)
			if not far:
				for j in 3:
					var p := seat.lerp(tip,(j+.5)/3.)
					m.box(p,Vector3(.63,1.5,2.04),M.BONE,M.STONE,Basis(Vector3.BACK,-side*.69))
				m.beam(tip-Vector3.UP*2.7,tip-Vector3.UP*4.1,.14,.16,M.BRASS)
				m.taper(tip-Vector3.UP*4.8,.83,.03,.26,M.PANES[2],M.LIGHT,6)
	if court==0:
		# Processional fan and three pierced quatrefoils.
		Arc._rib(m,Vector3(0,14.82,0),9.1,8.5,.88,1.92,M.ASHLAR,M.STONE,3 if far else 7)
		for j in [-1,0,1]:
			var center := Vector3(4.45*j,20.57-absf(j)*3.06,.46)
			var radius := 2.57 if j==0 else 1.68
			if far: m.wheel(center,radius,.41,M.BRASS,M.METAL,10)
			else:
				m.rose(center,radius,M.PANES[0],12 if j==0 else 8)
				m.pinnacle(center+Vector3(0,radius,-.46),.77,5.52-absf(j)*2.)
		if not far: Arc._rib(m,Vector3(0,14.8,1.),9.08,8.51,.21,.24,M.BRONZE,M.METAL,7)
	elif court==1:
		# Three open bell bays with real yokes and flared skirts.
		m.box(Vector3(0,19.48,0),Vector3(18.42,.82,1.48),M.BASALT)
		for j in [-1,0,1]:
			var h := 6.18-absf(j)*2.05
			var top := Vector3(j*6.,19.82+h,0)
			Arc._rib(m,Vector3(j*6.,19.82,0),3.,h,.75,1.54,M.ASHLAR,M.STONE,3 if far else 5)
			m.beam(top,top-Vector3.UP*1.14,.34,.65,M.IRON)
			m.taper(top-Vector3.UP*2.68,1.7,1.19,.62,M.BRONZE,M.METAL,6 if far else 10)
			m.taper(top-Vector3.UP*3.04,.36,1.53,1.19,M.BRASS,M.METAL,6 if far else 10)
			if not far:
				m.taper(top-Vector3.UP*3.6,.68,.23,.14,M.PANES[1],M.LIGHT,5)
				m.pinnacle(top,.88,h*.85)
	else:
		# Offset half-rings, carried by the two broken arms.
		for j in 2:
			var c := Vector3(-.22+j*.44,19.18+1.88*j,.95)
			var phase := j*PI+.21
			for k in 8:
				var a := c+m.radial(phase+k*.34)*6.63
				var b := c+m.radial(phase+(k+1)*.34)*6.63
				m.beam(a,b,.52,.66,M.BRONZE)
				if not far:
					m.beam(a+Vector3.BACK*.36,b+Vector3.BACK*.36,.11,.1,M.PANES[2],M.LIGHT)
	m.pose = Transform3D.IDENTITY

# A reduced profile, not a second tower. Parent visibility and the puzzle
# pivot still belong to the source belfry, and the lift stays unobstructed.
static func lantern(body: Node3D):
	var m := M.new()
	for q in 4:
		m.pose = Transform3D(Basis(Vector3.UP,q*PI*.5),Vector3.ZERO)
		var p := Vector3(11.85,0,11.85)
		m.taper(p,44.5,3.14,1.92,M.SLATE,M.STONE,6)
		m.taper(p+Vector3.UP*44.5,16.4,2.53,.06,M.BASALT,M.STONE,6)
		m.face(Vector3(-14,44.5,14),Vector3(14,44.5,14),Vector3(7,54,7),Vector3(-7,54,7),M.BASALT,M.STONE)
		m.face(Vector3(-7,54,7),Vector3(7,54,7),Vector3(12,63,12),Vector3(-12,63,12),M.SLATE,M.STONE)
		m.box(Vector3(0,44.65,13.86),Vector3(28.,.46,.85),M.ASHLAR)
		for s: int in [-1,1]:
			m.beam(Vector3(11.85*s,32,11.85),Vector3(0,43.5,11.85),1.11,1.4,M.ASHLAR,M.STONE)
			for j in 4:
				var p0:=Vector3(5.87*s,6.12+j*9.,13.13)
				var shaft:=Vector3.UP*5.78
				var x:=Vector3.RIGHT*1.51
				var crown:=p0+Vector3.UP*7.97
				var dye:=Color("90503d") if j%2 else Color("b77a49")
				m.face(p0-x,p0+x,p0+x+shaft,p0-x+shaft,dye,M.GLASS)
				m.face(p0-x+shaft,p0+x+shaft,crown+x*.04,crown-x*.04,dye,M.GLASS)
				m.strip(p0+Vector3.BACK*.07,crown+Vector3.BACK*.07,.38,Vector3.BACK,M.IRON)
				for u:int in [-1,1]:
					m.strip(p0+shaft+x*u,crown,.56,Vector3.BACK,M.ASHLAR,M.STONE)
	preload("res://native/world/streets/choir.gd").soundboard(m,true)
	m.cluster(body,"LanternProfile",[body.get_node("BellLantern")],118.,0.)

static func chapter(body: Node3D, side: int):
	var m := M.new()
	var archive := side<0
	if archive:
		for s: int in [-1,1]:
			m.face(Vector3(15*s,13.5,-15*s),Vector3(.06*s,24.,-15*s),Vector3(.06*s,24.,15*s),Vector3(15*s,13.5,15*s),M.SLATE,M.STONE)
			m.face(Vector3(-15*s,13.5,15*s),Vector3(15*s,13.5,15*s),Vector3(.06*s,24.,15*s),Vector3(-.06*s,24.,15*s),M.BASALT,M.STONE)
			m.wheel(Vector3(0,17.8,15.1*s),3.72,.66,M.BRONZE,M.METAL,10)
	else:
		preload("res://native/noctis_rift/cupola.gd").build(m,false)
	for s: int in [-1,1]:
		apsides(m,s,archive,true)
		# Follow the actual suspended walkway, never bridge a missing span.
		var start := Vector3(2.15*s,-.72,-side*14.)
		for k in 6:
			var a := start+Vector3(0,-3.82*sin(PI*k/6.),-side*37.*k/6.)
			var b := start+Vector3(0,-3.82*sin(PI*(k+1)/6.),-side*37.*(k+1)/6.)
			m.beam(a,b,.46,.61,M.BRONZE)
			m.beam(a,a+Vector3.UP*(.92+3.82*sin(PI*k/6.)),.29,.39,M.SLATE,M.STONE)
	var hall := body.get_node("Scriptorium" if archive else "Orrery")
	m.cluster(body,"HallProfile",[hall,body.get_node("Underbridge")],109.,0.)

# Chapels sit against the walls of the hall and its lower drum. Keep
# the same solid buttress lines at both ends of the HLOD transition.
static func apsides(m:M,s:int,archive:bool,far:bool):
	for i in 3:
		var p:=Vector3(s*14.15,0,(i-1)*9.)
		var y:=15.25 if i==1 else 12.8
		var rise:=9.2 if archive else 6.45
		m.taper(p-Vector3.UP*3.62,y+3.62,2.68,1.82,M.SLATE,M.STONE,6)
		m.taper(p+Vector3.UP*y,rise,2.42,.04,M.BASALT,M.ROOF,6)
		m.beam(p-Vector3.UP*3.,p+Vector3(-s*5.,-10,0),1.73,2.2,M.SLATE,M.STONE)
		if not far:
			for q in [1.22,8.5,y-.47]:
				m.taper(p+Vector3.UP*q,.55,2.42,2.57,M.ASHLAR,M.STONE,6)
			m.beam(p+Vector3.UP*y,p+Vector3(-s*2.7,12.9,0),.66,.73,M.BONE,M.STONE)
