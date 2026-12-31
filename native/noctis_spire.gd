extends RefCounted
const Bellworks = preload("res://native/urban_art/bellworks.gd")
const M = preload("res://native/noctis_masonry.gd")
const Crossing = preload("res://native/noctis_precinct.gd")
const Arcade = preload("res://native/noctis_architecture.gd")

static func tower(body: Node3D):
	var m := M.new()
	var approach := M.new()
	approach.pose = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(-22,0,0))
	Crossing.span(approach,18.,2.48,1.5,false)
	M.place(body,approach.bake(),"Approach",99.)
	var shade := M.new()
	for q in 4:
		m.pose = Transform3D(Basis(Vector3.UP,q*PI*.5),Vector3.ZERO)
		var p := Vector3(11.85,0,11.85)
		m.taper(p,44.5,3.14,1.92,M.SLATE)
		m.pinnacle(p+Vector3.UP*44.5,2.53,16.)
		for h: float in [5.,14.,23.,32.,43.]:
			m.taper(p+Vector3.UP*h,.65,2.92,3.18,M.ASHLAR)
			m.box(Vector3(0,h+.6,13.19),Vector3(25.,.38,.71),M.BRONZE,M.METAL)
		for s: int in [-1,1]:
			var post := Vector3(9.32*s,0,13.27)
			m.taper(post,34.,1.17,.62,M.ASHLAR,M.STONE,5)
			m.pinnacle(post+Vector3.UP*34.,1.21,7.)
			m.beam(post+Vector3(0,2,3.5),post+Vector3.UP*14.,1.26,1.36,M.SLATE,M.STONE)
			for j in 4:
				m.lancet(Vector3(5.87*s,6.12+j*9.,13.08),3.64,8.,M.PANES[1] if j%2 else M.AMBER)
		m.box(Vector3(0,44.65,13.86),Vector3(28.,.46,.85),M.ASHLAR)
		m.face(Vector3(-14,44.5,14),Vector3(14,44.5,14),Vector3(7,54,7),Vector3(-7,54,7),M.BASALT,M.ROOF)
		m.face(Vector3(-7,54,7),Vector3(7,54,7),Vector3(12,63,12),Vector3(-12,63,12),M.SLATE,M.STONE)
		for j in 5:
			var x := (j-2)*3.4
			m.beam(Vector3(x,44.5,14.),Vector3(x*.5,54,7),.22,.26,M.BRONZE)
			m.beam(Vector3(x*.5,54,7),Vector3(x,63,12),.22,.26,M.BRONZE)
		# Inside the shaft, lights and balconies stay on the perimeter.
		for j in 3:
			var y := 7.2+j*8.
			m.box(Vector3(0,y,-11.35),Vector3(22.,.45,1.52),M.SLATE)
			m.box(Vector3(0,y+.96,-10.68),Vector3(22.,.14,.15),M.BRONZE,M.METAL)
			for x: int in [-8,-4,0,4,8]:
				m.jamb(Vector3(x,y+.51,-10.69),Vector3(.19,.97,.18),M.BONE)
			for x: int in [-6,0,6]:
				m.lancet(Vector3(x,y+.5,-11.87),2.93,6.6,M.PANES[(q+j)%3])
		for s: int in [-1,1]:
			m.lancet(Vector3(s*6.4,33.,-11.91),3.35,9.,M.PANES[1])
			m.beam(Vector3(s*10.1,36,-10.1),Vector3(0,43.45,0),.45,.43,M.ASHLAR,M.STONE)
		if q==0 or q==2:
			Arcade._rib(m,Vector3(0,37.2,-12),3.02,5.3,.6,1.44,M.BONE,M.STONE,5)
	# A low-poly shadow volume replaces the seven solid roof tiers.
	shade.taper(Vector3.UP*44.5,18.5,18.,11.,M.BASALT,M.STONE,4)
	preload("res://native/world/streets/choir.gd").soundboard(m,false)
	M.place(body,m.bake(),"BellLantern",193.,shade.bake(true))
	preload("res://native/horizon/transepts.gd").lantern(body)
	var lobby := M.new()
	for s: int in [-1,1]:
		for x: int in [-8,-4,0,4,8]:
			lobby.lancet(Vector3(x,.45,-11.93),2.27,5.74,M.AMBER)
		lobby.pose = Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	lobby.pose = Transform3D(Basis(Vector3.UP,PI*.5),Vector3.ZERO)
	Arcade._rib(lobby,Vector3(0,4.7,-11.88),2.85,3.93,.58,.86,M.BONE,M.STONE,5)
	M.place(body,lobby.bake(),"LiftNave",42.)

static func hall(body: Node3D, side: int):
	var m := M.new()
	var shade := M.new()
	var archive := side<0
	var glass: Color = M.PANES[1 if archive else 2]
	# A pitched archive roof versus a faceted copper observatory dome.
	if archive:
		for s: int in [-1,1]:
			m.face(Vector3(15*s,13.5,-15*s),Vector3(.06*s,24.,-15*s),Vector3(.06*s,24.,15*s),Vector3(15*s,13.5,15*s),M.SLATE,M.ROOF)
			m.face(Vector3(-15*s,13.5,15*s),Vector3(15*s,13.5,15*s),Vector3(.06*s,24.,15*s),Vector3(-.06*s,24.,15*s),M.BASALT,M.STONE)
			m.pose = Transform3D(Basis(Vector3.UP,PI if s<0 else 0.),Vector3.ZERO)
			m.verge(15.,13.5,24.,15.,12)
			m.rose(Vector3(0,17.8,15.1),3.72,glass)
			m.pose = Transform3D.IDENTITY
		m.crest(Vector3(0,24.,-15),30.,24)
		for j in 7:
			m.pinnacle(Vector3(0,23.82,j*4.7-14),.68,2.+(j%3)*1.35)
	else:
		for k in 5:
			var a := k*PI*.1
			var b := a+PI*.1
			m.taper(Vector3.UP*(13.5+sin(a)*11.),(sin(b)-sin(a))*11.,13.7*cos(a),maxf(.05,13.7*cos(b)),M.SLATE if k%2 else M.BASALT,M.METAL,16)
		for k in 12:
			var axis := Vector3(sin(k*PI/6.),0,cos(k*PI/6.))
			for j in 4:
				var a := j*PI/8.
				var b := a+PI/8.
				m.beam(axis*13.81*cos(a)+Vector3.UP*(13.5+sin(a)*11.),axis*13.81*cos(b)+Vector3.UP*(13.5+sin(b)*11.),.24,.24,M.BRASS)
		m.pinnacle(Vector3.UP*24.,2.03,5.2)
	shade.taper(Vector3.UP*13.5,10.,17.,2.,M.BASALT,M.STONE,8 if not archive else 4)
	for edge: int in [-1,1]:
		for k in 5:
			var h := 26.+k*6.
			var p := Vector3(edge*(19.+k*2.),6.,k*7.-14.)
			m.pinnacle(p,4.71,8.+posmod(k+side,3)*3.64)
			m.taper(p-Vector3.UP*(h+8.),8.,.07,4.32,M.BASALT,M.STONE,4)
			m.beam(p,Vector3(edge*13.8,12.5,p.z*.83),1.14,1.42,M.ASHLAR,M.STONE)
		m.pose = Transform3D(Basis(Vector3.UP,-edge*PI*.5),Vector3(edge*13,0,0))
		for j in 4:
			var p := Vector3(j*5.-7.5,.65,.08)
			m.lancet(p,3.3,10.84,glass if j%2 else M.AMBER)
		for j in 5:
			var p := Vector3(j*5.-10.,0,1.2)
			m.box(p+Vector3.UP*8.68,Vector3(1.62,.46,1.6),M.ASHLAR)
			m.beam(p+Vector3.UP*8.8,p+Vector3(0,12.49,4.4),.41,.45,M.BONE,M.STONE)
		m.pose = Transform3D.IDENTITY
	m.pose = Transform3D(Basis(Vector3.UP,PI if side>0 else 0.),Vector3(0,0,side*10))
	Arcade._gate(m,Vector3.ZERO)
	for s: int in [-1,1]:
		m.rose(Vector3(7.84*s,6.,-2.88),4.52,glass)
	m.pose = Transform3D(Basis(Vector3.UP,PI if side>0 else 0.),Vector3(0,0,-side*14))
	Arcade._rib(m,Vector3(0,5.12,0),2.98,5.67,.67,1.74,M.BONE,M.STONE)
	if archive: Bellworks.register(body,m)
	for s: int in [-1,1]:
		for x: int in [5,9,12]:
			m.lancet(Vector3(s*x,.8,.1),2.51,10.,glass)
	M.place(body,m.bake(),"Scriptorium" if archive else "Orrery",184.,shade.bake(true))
	# A separate run follows only the real 37 m high crossing.
	var truss := M.new()
	truss.pose.origin = Vector3(0,0,-side*32.5)
	preload("res://native/world/streets/choir.gd").underside(truss,side)
	Crossing.span(truss,37.,2.48,1.66,false)
	Bellworks.coping(truss,archive)
	var fires: Array[Transform3D] = []
	for s: int in [-1,1]:
		for k in 5:
			var at := Vector3(s*2.38,1.68,-side*(16.+8.*k))
			truss.taper(at-truss.pose.origin,.44,.29,.2,M.BRONZE,M.METAL,6)
			fires.append(Transform3D(Basis.from_scale(Vector3.ONE*.71),at+Vector3.UP*.44))
	preload("res://assets/noctis/kit.gd").place(body,"PR_Cresset","Watchfires",fires,22.,87.)
	M.place(body,truss.bake(),"Underbridge",135.)
	preload("res://native/horizon/transepts.gd").chapter(body,side)

static func crown(body: Node3D, sky: Node3D):
	var m := M.new()
	for i in 4:
		m.pose = Transform3D(Basis(Vector3.UP,i*PI*.5),Vector3.ZERO)
		m.pinnacle(Vector3(11,6,11),1.55,8.)
		m.box(Vector3(0,1.59,12.81),Vector3(26.15,.22,.6),M.BRASS,M.METAL)
		for j in 17:
			var p := Vector3(j*1.45-11.6,.71,12.48)
			m.taper(p-Vector3.UP*.78,1.57,.21,.12,M.SLATE,M.STONE,5)
			var tip := p+Vector3(0,.99,.33)
			m.taper(tip,.24,.082,.146,M.BRONZE,M.METAL,6)
			m.taper(tip+Vector3.UP*.24,.44,.146,.008,M.BRASS,M.METAL,6)
			if j<16:
				var iris := p+Vector3(.725,.163,-.085)
				m.wheel(iris,.51,.078,M.BRONZE,M.METAL,12)
				m.fine_detail = true
				for k in 4:
					m.wheel(iris+m.radial(k*PI*.5)*.245,.225,.043,M.BRASS,M.METAL,8)
				m.fine_detail = false
	m.pose = Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,-.073,0))
	m.wheel(Vector3.ZERO,8.,.27,M.BRONZE,M.METAL,48)
	m.wheel(Vector3.ZERO,5.2,.21,M.BRASS,M.METAL,48)
	for i in 24:
		var ray := m.radial(i*PI/12.)
		m.strip(ray*5.2,ray*(7.7 if i%2 else 10.),.14,Vector3.BACK,M.BRONZE)
		var end := ray*(5. if i%2 else 2.3)
		m.strip(ray*.82,end,.12,Vector3.BACK,M.PANES[1],M.GLASS)
	M.place(body,m.bake(),"CrownParapet",69.)
	# Revolve with the puzzle instead of advancing a second animation clock.
	var city := M.new()
	for i in 24:
		var sign_y := 1. if i%2 else -1.
		var phi := TAU*i/24.
		var axis := Vector3(sin(phi),0,cos(phi))
		var h := 6.+float((7*i)%11)
		var rot := Basis(Vector3.UP,phi+PI)*Basis(Vector3.BACK,0. if sign_y>0 else PI)
		city.pose = Transform3D(rot,axis*(44.+(i%3)*8.))
		city.pinnacle(Vector3.UP*(4.+h),4.31,6.+i%5)
		city.box(Vector3.UP*(h+4.),Vector3(5.51,.43,5.51),M.ASHLAR)
		city.box(Vector3.UP*4.,Vector3(5.3,.39,5.3),M.BRONZE,M.METAL)
		city.taper(Vector3.UP*-2.,6.,.11,3.58,M.SLATE,M.STONE,4)
		for s: int in [-1,1]:
			city.lancet(Vector3(s*1.18,4.54,2.6),1.4,h-.98,M.PANES[i%3])
	M.place(sky,city.bake(),"InvertedChoir",190.)

# The tread, rails and canopy move together on the existing 32 m car.
static func carriage(lift: Node3D):
	var m := M.new()
	m.box(Vector3(0,-.24,0),Vector3(3.6,.27,3.6),M.IRON,M.METAL)
	for k in 12:
		m.box(Vector3((k-5.5)*.291,-.127,0),Vector3(.285,.054,3.52),Color("805136"),M.ASH)
	for side: int in [-1,1]:
		m.pose = Transform3D(Basis(Vector3.UP,PI if side<0 else 0.),Vector3(0,0,1.68*side))
		for s: int in [-1,1]:
			var p := Vector3(1.68*s,-.08,0)
			m.taper(p,3.23,.098,.078,M.IRON,M.METAL)
			for h: float in [.06,1.1,2.61]:
				m.taper(p+Vector3.UP*h,.138,.152,.124,M.BRONZE,M.METAL)
			m.beam(p+Vector3.UP*2.41,Vector3(.93*s,3.07,0),.092,.086,M.BRONZE)
		for h: float in [.08,1.09,3.04]:
			m.box(Vector3(0,h,0),Vector3(3.55,.11,.16),M.BRASS,M.METAL)
		for j in 6:
			var foot := Vector3((j-2.5)*.535,.13,0)
			m.beam(foot,foot+Vector3.UP*.93,.038,.048,M.IRON)
			for s: int in [-1,1]:
				m.beam(foot,foot+Vector3(.249*s,.46,0),.037,.045,M.BRONZE)
				m.beam(foot+Vector3(.249*s,.46,0),foot+Vector3.UP*.9,.037,.045,M.BRONZE)
	m.pose = Transform3D.IDENTITY
	m.box(Vector3(0,3.14,0),Vector3(3.6,.13,3.6),Color("744e34"),M.ASH)
	m.pose = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.UP*3.05)
	m.wheel(Vector3.ZERO,1.36,.066,M.BRASS,M.METAL,24)
	m.wheel(Vector3.ZERO,.64,.05,M.AMBER,M.LIGHT)
	for j in 12:
		var r := m.radial(j*TAU/12.)
		m.strip(r*.624,r*1.36,.051,Vector3.BACK,M.BRONZE)
	M.place(lift,m.bake(),"Carriage",52.)

# The brass carriage and both CC0 cabinets inherit the same inversion.
# Shelf heights are measured from the original cabinet mesh in metres.
static func library(stacks: Node3D):
	var m := M.new()
	var poses: Array[Transform3D] = []
	var cabinets: Array[Transform3D] = []
	var books: Array[Transform3D] = []
	for s: int in [-1,1]:
		for z: int in [-7,0,7]:
			var bay := Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(s*8,0,z))
			poses.append(bay)
			for edge: int in [-1,1]:
				var foot := Vector3(1.326*edge,0,0)
				cabinets.append(bay*Transform3D(Basis.from_scale(Vector3.ONE*1.92),foot))
				for shelf in 6:
					var y: float = 1.92*[.107,.392,.672,.961,1.276,1.664][shelf]
					var offset := .59*cos(shelf*1.7+z+edge)
					var at := foot+Vector3(offset,y,.255)
					books.append(bay*Transform3D(Basis.from_scale(Vector3(3.06,1.77,1.87)),at))
		m.box(Vector3(s*2.718,2.,0),Vector3(.116,4.,1.46),Color("55382c"),M.ASH)
		for depth: float in [-.665,.665]:
			m.taper(Vector3(2.68*s,0,depth),4.,.102,.085,M.BRONZE,M.METAL)
			for h: float in [.09,1.82,3.88]:
				m.taper(Vector3(2.68*s,h,depth),.091,.145,.133,M.BRASS,M.METAL)
		m.box(Vector3(0,2.,s*.02),Vector3(5.37,3.93,.038),Color("523327"),M.ASH)
	m.box(Vector3(0,4.,0),Vector3(5.59,.125,1.53),M.BRONZE,M.METAL)
	# The rear face remains visible after inversion. Bound runs share the
	# simple backs and gilt title bands in the same draw as the carriage.
	for height: float in [.107,.392,.672,.961,1.276,1.664]:
		for j in 13:
			var h := .29+.036*posmod(j*7+int(height*10),5)
			var p := Vector3((j-6)*.396,height*1.92+h*.5,-.28)
			m.box(p,Vector3(.385,h,.444),Color("59322e") if j%3 else M.SLATE,M.CLOTH)
			m.fine_detail = true
			m.box(p+Vector3(0,.054,-.227),Vector3(.25,.071,.018),M.BONE,M.CLOTH)
			m.fine_detail = false
	m.repeat_on(stacks,poses,"Bindings",65.)
	var kit = preload("res://assets/noctis/kit.gd")
	kit.furnish(stacks,"Cabinet",cabinets,18.,65.)
	kit.furnish(stacks,"Codices",books,10.,35.)

static func firmament(orbits: Node3D):
	var m := M.new()
	for j in 24:
		var angle := j*TAU/24.
		var axis := Vector3(cos(angle),0,sin(angle))
		var point := axis*7.
		m.beam(point,Vector3(cos(angle+PI/12.),0,sin(angle+PI/12.))*7.,.054,.072,M.BRONZE)
		m.taper(point-Vector3.UP*.31,.31,.016,.174,M.BRASS,M.METAL,6)
		m.taper(point,.31,.174,.016,M.BRASS,M.METAL,6)
		if j%3: continue
		var planet := axis*4.+Vector3.UP*sin(angle)*2.
		m.beam(point,planet,.04,.05,M.BRASS)
		for k in 6:
			var a := k*PI/6.
			var b := a+PI/6.
			m.taper(planet-Vector3.UP*.389*cos(a),.389*(cos(a)-cos(b)),maxf(.002,.389*sin(a)),maxf(.002,.389*sin(b)),M.AMBER if k==2 else M.BRONZE,M.GLASS if k==2 else M.METAL,10)
	M.place(orbits,m.bake(),"Epicycle",70.)
