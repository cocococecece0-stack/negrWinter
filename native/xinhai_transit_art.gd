extends RefCounted
## Curved lofts attached to the existing carriage, ferry and station meshes.
const Kit = preload("res://native/xinhai_joinery.gd")
const Craft = preload("res://native/xinhai_craft.gd")
const DARK := Color("112f3b")
const JADE := Color("286c6d")
const COPPER := Color("cd8957")
const WHITE := Color("ece3ce")
const RUBY := Color("b93423")
const LAMP := Color("ffd996")

static func _rim(m: Kit, center: Vector3, radius: float, width: float, paint: Color, segments := 12):
	for k in segments:
		var a := TAU*k/segments
		var b := TAU*(k+1)/segments
		var outer := Vector3(cos(a),sin(a),0)*radius
		var next := Vector3(cos(b),sin(b),0)*radius
		m.beam(center+outer,center+next,width,width,WHITE if k%3==0 else paint,Kit.PAINT)

static func ferry(m: Kit):
	# Flared chines meet the existing deck just below its rubbing strake.
	for k in 24:
		var ends: Array[Vector3] = []
		for j in [k,k+1]:
			var a: float = TAU*j/24.
			var x := signf(cos(a))*pow(absf(cos(a)),.51)
			var z := signf(sin(a))*pow(absf(sin(a)),.51)
			ends.append(Vector3(x*2.046,-.176,z*2.31))
		var u := ends[0]
		var v := ends[1]
		var a1 := u*Vector3(.79,1.,.81)-Vector3.UP*.68
		var b1 := v*Vector3(.79,1.,.81)-Vector3.UP*.68
		m.face(u,v,b1,a1,JADE,Kit.METAL)
		m.beam(u,v,.087,.083,DARK)
		m.fine_detail = true
		m.beam(u.lerp(a1,.28),v.lerp(b1,.28),.041,.056,WHITE)
		m.fine_detail = false
	for s: float in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,s*PI*.5),Vector3(s*1.98,0,0))
		_rim(m,Vector3(0,.81,.04),.343,.098,RUBY)
		for x: float in [-1.,1.]:
			var p := Vector3(x*1.22,.87,0)
			m.beam(p,p+Vector3(0,-.84,.093),.054,.063,WHITE,Kit.CLOTH)
			Craft.lathe(m,p+Vector3(0,-1.38,.093),[Vector2(0,.048),Vector2(.12,.148),Vector2(.49,.148),Vector2(.57,.067)],DARK,Kit.PAINT)
			m.box(Vector3(x*.84,1.89,-.19),Vector3(.061,1.31,.12),COPPER,Kit.METAL)
			m.fine_detail = true
			# Rolled gunwale cleats and the return leg of the fender line.
			var post := Vector3(x*1.22,.869,.037)
			m.beam(post-Vector3.RIGHT*.134,post+Vector3.RIGHT*.134,.046,.041,COPPER)
			m.beam(post+Vector3(.098,0,0),post+Vector3(0,-.863,.062),.026,.021,WHITE,Kit.CLOTH)
			for level: float in [-.357,-.083]:
				Craft.lathe(m,Vector3(post.x,level,.093),[Vector2(0,.147),Vector2(.015,.155),Vector2(.047,.147)],JADE,Kit.PAINT)
			for i in 6:
				m.box(Vector3(x*.84,2.05+i*.074,-.117),Vector3(1.58,.039,.068),COPPER,Kit.ASH)
			m.fine_detail = false
	m.pose = Transform3D.IDENTITY

static func carriage(m: Kit):
	# Rounded windscreens, pilot skirts and swept roof shoulders, with
	# open sight lines at passenger eye height and at the animated gates.
	for s: float in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,PI if s<0 else 0.),Vector3(0,0,5.*s))
		for k in 12:
			var a := (k-6.)/6.
			var b := a+1./6.
			var u := Vector3(1.56*a,.86,.11+.52*(1.-a*a))
			var v := Vector3(1.56*b,.86,.11+.52*(1.-b*b))
			var low := Vector3(.965,1.,.73)
			var high := Vector3(.96,1.,.6)
			m.face(u*low-Vector3.UP*1.15,v*low-Vector3.UP*1.15,v,u,JADE,Kit.METAL)
			m.face(u,v,v*high+Vector3.UP*.58,u*high+Vector3.UP*.58,DARK,Kit.GLASS)
			m.beam(u,v,.061,.068,LAMP,Kit.LIGHT)
			var t := u*high+Vector3.UP*1.64
			var w := v*high+Vector3.UP*1.64
			m.face(t,w,w*Vector3(1.,1.,.08)+Vector3.UP*.53,t*Vector3(1.,1.,.08)+Vector3.UP*.53,WHITE,Kit.METAL)
			if k%3==0: m.beam(u,t,.059,.07,DARK)
		m.fine_detail = true
		for hand: float in [-1.,1.]:
			var pivot := Vector3(hand*.73,.887,.558)
			var tip := Vector3(hand*.32,1.18,.496)
			m.beam(pivot,tip,.028,.026,COPPER,Kit.METAL)
			m.beam(tip+Vector3(-.083,-.214,.088),tip+Vector3(.083,.214,-.088),.031,.027,DARK)
			var vent := Vector3(.62*hand,3.104,-2.93)
			m.box(vent,Vector3(.77,.129,1.48),WHITE,Kit.METAL)
			for fin in 9:
				m.jamb(vent+Vector3(0,.078,(fin-4)*.144),Vector3(.68,.034,.097),DARK,Kit.METAL)
		m.fine_detail = false
		m.pose = Transform3D(Basis(Vector3.UP,s*PI*.5),Vector3(s*1.56,0,0))
		for i in 6:
			var a := TAU*i/24.
			var b := TAU*(i+1)/24.
			var u := Vector3(0,2.62+.47*sin(a),-.27+.42*cos(a))
			var v := Vector3(0,2.62+.47*sin(b),-.27+.42*cos(b))
			var span := Vector3.RIGHT*5.
			m.face(u-span,u+span,v+span,v-span,WHITE,Kit.METAL)
		for end: float in [-1.,1.]:
			m.box(Vector3(3.*end,2.46,.038),Vector3(3.89,.36,.11),JADE,Kit.INLAY)
			m.box(Vector3(3.*end,2.31,.105),Vector3(3.86,.052,.055),LAMP,Kit.LIGHT)
			m.fine_detail = true
			for j in 4:
				m.jamb(Vector3((1.27+j*1.12)*end,1.61,.02),Vector3(.064,1.44,.081),COPPER,Kit.METAL)
			for j in 12:
				m.jamb(Vector3(end*(.15+.158*j),3.175,-.542),Vector3(.081,.23,.112),DARK,Kit.METAL)
			m.fine_detail = false
	m.pose = Transform3D.IDENTITY

static func station(library, wing: Node3D, stop: int):
	var clocks: Array[Transform3D] = []
	var piers: Array[Transform3D] = []
	var walls: Array[Transform3D] = []
	# Jade at the gardens, blue enamel on the canal, iron oxide in the yard.
	var paint: Array[Color] = [Color(.023,.24,.167),Color(.028,.083,.123),Color(.42,.075,.043)]
	var tones: Array[Color] = [paint[stop]]
	for s: float in [-1.,1.]:
		clocks.append(Transform3D(Basis(Vector3.UP,PI if s<0 else 0.),Vector3(0,4.86,s*5.31)))
		walls.append(Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(4.7,9.43,3.*s)))
		for end: float in [-1.,1.]:
			piers.append(Transform3D(Basis.IDENTITY,Vector3(s*4.4,0,5.*end)))
	library.place(wing,"station","StationClock","Dials",clocks,tones,19.,96.)
	library.place(wing,"station","LanternPier","PierLights",piers,tones,15.,81.)
	library.place(wing,"station","Windbreak","BronzeFrames",walls,tones,21.,96.)
	library.place(wing,"station","SafetyGlass","GlassPanels",walls,tones,21.,96.,library.glass)

static func saloon(library, car: Node3D, cabin: Node3D):
	var banks: Array[Transform3D] = []
	var former: Array[Transform3D] = []
	var grips: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var tones: Array[Color] = [Color(.034,.19,.182),Color(.036,.103,.21)]
	for side: float in [-1.,1.]:
		var basis := Basis(Vector3.UP,-side*PI*.5)
		rails.append(Transform3D(basis,Vector3(side*.82,2.35,0)))
		for end: float in [-1.,1.]:
			var seat := Vector3(side*1.13,0,end*3.)
			banks.append(Transform3D(basis,seat))
			former.append(Transform3D(Basis.from_scale(Vector3(.62,.56,3.3)),seat+Vector3.UP*.28))
			for j in 4:
				grips.append(Transform3D(basis,Vector3(side*.82,2.35,end*(1.46+j*.84))))
	if library.remove_boxes(car,former):
		library.place(cabin,"express","SixSeatBank","Benches",banks,tones,12.,50.)
	library.place(cabin,"express","StrapHandle","Handles",grips,tones,9.,26.)
	library.place(cabin,"express","LightingRail","Rails",rails,tones,13.,52.)
