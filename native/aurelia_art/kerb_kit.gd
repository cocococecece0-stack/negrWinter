extends RefCounted
## The 7.15–8 m furniture strip lies between the kerb and the 8.8 m
## pedestrian lane. Never extend it into a dropped crossing or the lift path.
const K = preload("res://native/architecture_mesh.gd")
const STEEL := Color("8a9697")
const DARK := Color("263640")
const RED := Color("db7031")
const WHITE := Color("ede9d6")
const REFLECTOR := 11
const ENAMEL := [Color("3c5453"),Color("92412f"),Color("235b47"),Color("385375")]

# Continuous six-sided steel tube swept over the two bent shoulders.
static func stand(m: K, at: Vector3, color: Color):
	var last := PackedVector3Array()
	for j in 10:
		var right := j>=5
		var a := (maxi(0,j-1) if not right else mini(3,j-5)+3)*PI/6.
		var radial := Vector3(0,sin(a),-cos(a))
		var p := at+Vector3(0,.688,.234 if right else -.234)+radial*.127
		if j==0 or j==9:
			p.y = at.y+.016
			m.taper(p-Vector3.UP*.017,.036,.086,.086,DARK,K.METAL,8)
			m.taper(p+Vector3.UP*.02,.067,.044,.04,STEEL,K.METAL,8)
		var row := PackedVector3Array()
		for k in 6:
			var theta := k*TAU/6.
			row.append(p+.026*(Vector3.RIGHT*cos(theta)+radial*sin(theta)))
		if last.size():
			for k in 6: m.face(last[k-1],last[k],row[k],row[k-1],color,K.METAL)
		last = row

static func rail(m: K, z: float, area: int):
	var p := Vector3(7.51,-.091,z)
	for offset in [-1.36,0.,1.36]:
		var foot: Vector3 = p+Vector3.BACK*offset
		m.taper(foot,.105,.094,.082,DARK,K.METAL,6)
		m.taper(foot+Vector3.UP*.1,.848,.047,.042,ENAMEL[area],K.METAL,6)
		m.taper(foot+Vector3.UP*.942,.048,.058,.008,STEEL,K.METAL,6)
		m.taper(foot+Vector3.UP*.71,.069,.049,.049,WHITE,REFLECTOR,6)
	for y in [.237,.917]:
		m.box(p+Vector3.UP*y,Vector3(.051,.061,2.765),ENAMEL[area],K.METAL)
	for s in [-1.,1.]:
		if area==1:
			m.beam(p+Vector3(0,.24,1.35*s),p+Vector3.UP*.91,.034,.03,STEEL)
		else:
			for j in 3:
				m.box(p+Vector3(0,.58,(j+1)*.34*s),Vector3(.033,.691,.033),STEEL,K.METAL)

static func verge(m: K, side: int, area: int):
	if side==area:
		for j in 3:
			stand(m,Vector3(7.61,-.091,32.66+1.21*j),STEEL if j==1 else ENAMEL[area])
	if (side+area)%2==1: rail(m,41.83,area)
	# Parking restriction plate with painted direction chevron.
	var pole := Vector3(7.48,-.091,17.23)
	m.taper(pole,2.74,.035,.035,STEEL,K.METAL,6)
	m.taper(pole,.123,.089,.081,DARK,K.METAL,6)
	var center := pole+Vector3(0,2.458,.053)
	# Only the face carries reflective enamel. The galvanised reverse
	# shows the bands that clamp it to the post, including at night.
	m.box(center,Vector3(.426,.591,.039),STEEL,K.METAL)
	m.strip(center+Vector3(-.201,0,.021),center+Vector3(.201,0,.021),.567,Vector3.BACK,WHITE,REFLECTOR)
	m.jamb(center+Vector3(0,.18,.026),Vector3(.378,.18,.014),ENAMEL[area],K.PAINT)
	m.strip(center+Vector3(-.134,-.085,.036),center+Vector3(.136,-.085,.036),.047,Vector3.BACK,DARK,K.PAINT)
	for s in [-1.,1.]:
		m.strip(center+Vector3(.144,-.085,.037),center+Vector3(.047,s*.091-.085,.037),.036,Vector3.BACK,DARK,K.PAINT)
		m.box(center+Vector3(0,s*.188,-.052),Vector3(.271,.042,.082),DARK,K.METAL)
	m.strip(center+Vector3(-.173,-.227,.026),center+Vector3(.173,-.227,.026),.044,Vector3.BACK,RED,REFLECTOR)

static func inlet(m: K, z: float):
	# One recessed pan. Open slots read against the dark interior. Only
	# the upper webs are visible from pavement height.
	var p := Vector3(6.54,-.072,z)
	m.box(p,Vector3(.65,.02,1.23),Color("111a1a"),K.METAL)
	p.y = -.051
	for s in [-1.,1.]:
		var rim := p+Vector3(s*.301,0,0)
		m.strip(rim-Vector3.BACK*.603,rim+Vector3.BACK*.603,.047,Vector3.UP,STEEL)
		for e in [-.54,.54]:
			var key := rim+Vector3(0,.004,e)
			m.strip(key-Vector3.RIGHT*.014,key+Vector3.RIGHT*.014,.024,Vector3.UP,DARK)
	for i in 10:
		var web := p+Vector3(0,.001,.128*i-.576)
		m.strip(web-Vector3.RIGHT*.288,web+Vector3.RIGHT*.288,.041,Vector3.UP,STEEL)

# Front arris, chipped corner, level crown and back. Integral crossing
# ramps at the existing zebra, with 0.02 m chamfers and saw cuts.
static func course(m: K, side: float, area: int, turn: int):
	var saved := m.fine_detail
	var paint := [Color("aaa89d"),Color("ac937e"),Color("979c8e"),Color("979fa3")][area] as Color
	var points := [11.62,12.93,25.63,27.19,31.03,32.47,49.98]
	var levels := [-.055,.069,.069,.021,.021,.069,.069]
	for j in range(1,points.size()):
		var a := _stone(side,points[j-1],levels[j-1])
		var b := _stone(side,points[j],levels[j])
		for k in 5:
			var tint := paint if k>0 else paint.darkened(.22)
			if side>0.: m.face(a[k],b[k],b[k+1],a[k+1],tint,K.STONE)
			else: m.face(b[k],a[k],a[k+1],b[k+1],tint,K.STONE)
		if j in [2,6]:
			m.fine_detail = true
			var n := roundi((points[j]-points[j-1])/1.6)
			for t in range(1,n):
				var z := lerpf(points[j-1],points[j],float(t)/n)
				var chip := .064 if (turn+t+area)%5==0 else .012
				var x := side*7.067
				var p := Vector3(x,.071,z)
				var u := Vector3.RIGHT*.137
				var v := Vector3.BACK*.009
				m.face(p-u-v,p-u+v,p+u+v,p+u-v,Color("514e47"),K.STONE)
				if chip>.05:
					var lip := Vector3(x-.103*side,.069,z)
					m.beam(lip-v*6.,lip+v*3.,.027,.053,Color("76675b"),K.STONE)
			m.fine_detail = saved

static func _stone(s: float, z: float, top: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(s*6.936,-.099,z),Vector3(s*6.936,top-.017,z),
		Vector3(s*6.955,top,z),Vector3(s*7.222,top,z),
		Vector3(s*7.241,top-.019,z),Vector3(s*7.241,-.099,z)])

# Mechanical back of the signal housing. The live hood and lenses end up
# in front of the plate. The pole axis and arm are those of signals.py.
static func backplate(m: K):
	var post := Vector3(7.52,-.09,11.4)
	m.taper(post,.064,.27,.239,DARK,K.METAL,8)
	m.taper(post+Vector3.UP*.37,.079,.165,.152,STEEL,K.METAL,8)
	for height in [3.05,3.63,4.86]:
		var y: float = height-.073
		m.taper(Vector3(7.52,y,11.4),.146,.118,.118,DARK,K.METAL,8)
	for s in [-1.,1.]:
		m.jamb(Vector3(3.35+s*.226,4.24,11.297),Vector3(.051,1.24,.054),STEEL,K.METAL)
	for y in [3.685,4.795]:
		m.jamb(Vector3(3.35,y,11.271),Vector3(.51,.064,.072),DARK,K.METAL)
	# Service disconnect and a protected lead on the rear of the housing.
	m.box(Vector3(3.35,4.218,11.236),Vector3(.236,.274,.155),DARK,K.METAL)
	m.beam(Vector3(3.35,4.327,11.21),Vector3(3.35,4.845,11.383),.043,.047,STEEL)
