extends RefCounted
## Interior millwork in room metres. All fixed pieces share the fittings draw.
const Kit = preload("res://native/architecture_mesh.gd")
const WOOD = Color("ae8057")
const DARK = Color("663d26")
const IRON = Color("38414b")
const STEEL = Color("8b9794")
const RED = Color("a94131")
const CREAM = Color("e0d7be")
const LAMP = Color("ffe2ae")
const GLASS = Color("34565b")
const BRASS = Color("b58c4d")

static func dress(m: Kit, label: String, accent: Color):
	var flat := label.begins_with("Flat")
	# Floor top and ceramic skirting sit just above the existing slab.
	m.face(Vector3(-3.88,.029,3.38),Vector3(3.88,.029,3.38),Vector3(3.88,.029,-3.38),Vector3(-3.88,.029,-3.38),WOOD if flat else CREAM,Kit.PARQUET if flat else Kit.TILE)
	for s in [-1.,1.]:
		m.box(Vector3(3.83*s,2.91,0),Vector3(.094,.21,6.82),CREAM)
		m.box(Vector3(3.79*s,2.81,0),Vector3(.12,.072,6.82),WOOD,Kit.ASH)
		m.taper(Vector3(s*.71,.06,-3.17),2.99,.042,.042,STEEL,Kit.METAL)
		m.box(Vector3(.64*s,.73,-3.17),Vector3(.22,.065,.071),STEEL,Kit.METAL)
		m.box(Vector3(.71*s,.84,-3.17),Vector3(.13,.039,.13),RED,Kit.PAINT)
		m.box(Vector3(.93*s,1.3,3.34),Vector3(.18,2.6,.19),DARK,Kit.ASH)
	m.box(Vector3(0,2.93,-3.32),Vector3(7.66,.19,.12),CREAM)
	m.box(Vector3(0,2.71,0),Vector3(.35,.064,.35),LAMP,Kit.LIGHT)
	m.box(Vector3(0,2.48,-3.32),Vector3(1.42,.48,.035),accent,Kit.PAINT)
	if flat:
		_flat(m,label=="Flat 02",accent)
	elif label=="Shop":
		_grocery(m)
	else:
		_workbench(m)
	# Small trim, shelf labels and radiator hardware only at close range.
	m.fine_detail = true
	# Inside the existing fittings LOD and power circuit.
	_wall_set(m,label,accent)
	for row in 4:
		var y := .23+row*.5
		m.box(Vector3(-2.27,y,-2.536),Vector3(2.25,.054,.031),BRASS,Kit.METAL)
		if flat:
			for i in 10:
				var x := -3.22+i*.2
				m.box(Vector3(x,y+.092,-2.585),Vector3(.145,.019,.018),BRASS,Kit.METAL)
				m.box(Vector3(x,y+.187,-2.584),Vector3(.124,.051,.017),CREAM)
		else:
			for i in 5:
				m.box(Vector3(-3.1+i*.41,y,-2.51),Vector3(.19,.079,.018),CREAM)
	for j in 2:
		m.box(Vector3(0,.19+j*.47,-3.25),Vector3(1.38,.061,.097),CREAM,Kit.METAL)
	m.fine_detail = false

static func _flat(m: Kit, bedroom: bool, accent: Color):
	# Small framed landscapes made from overlapping cut layers.
	var x := 1.99
	m.box(Vector3(x,1.97,-3.306),Vector3(2.23,1.21,.104),DARK,Kit.ASH)
	m.box(Vector3(x,1.97,-3.247),Vector3(2.11,1.09,.043),CREAM)
	m.box(Vector3(x,1.97,-3.219),Vector3(1.89,.89,.022),Color("968077") if bedroom else Color("627c8d"),Kit.PAINT)
	for i in 6:
		var px := x-.942+i*.314
		var y := 1.86+.24*sin(i*2.15+float(bedroom))
		var ny := 1.86+.24*sin((i+1)*2.15+float(bedroom))
		m.face(Vector3(px,1.53,-3.202),Vector3(px+.314,1.53,-3.202),Vector3(px+.314,ny,-3.202),Vector3(px,y,-3.202),accent,Kit.PAINT)
	var tint := Color("794b37") if bedroom else Color("285a58")
	for j in 5:
		m.box(Vector3(1.9,.054+j*.00035,.75-j*.077),Vector3(2.94,.004,.042),CREAM if j%2 else tint,Kit.CLOTH)
	if bedroom:
		# Folded wool runner over the mattress and its hanging front edge.
		m.box(Vector3(2.,.749,-1.21),Vector3(2.74,.071,.69),accent,Kit.CLOTH)
		m.box(Vector3(2.,.563,-.859),Vector3(2.74,.385,.05),accent,Kit.CLOTH)
		for s in [-1.,1.]:
			m.box(Vector3(2.+s*1.11,.567,-.826),Vector3(.067,.363,.024),CREAM,Kit.CLOTH)
			m.box(Vector3(2.+s*1.11,.79,-1.21),Vector3(.067,.018,.72),CREAM,Kit.CLOTH)
		# Sewing machine on the writing desk, with flywheel and needle.
		m.box(Vector3(-2.55,.916,.72),Vector3(.93,.084,.48),IRON,Kit.METAL)
		m.box(Vector3(-2.28,1.135,.72),Vector3(.187,.47,.24),GLASS,Kit.PAINT)
		m.box(Vector3(-2.52,1.373,.72),Vector3(.66,.158,.222),GLASS,Kit.PAINT)
		m.taper(Vector3(-2.79,1.15,.72),.24,.049,.092,STEEL,Kit.METAL)
		m.taper(Vector3(-2.79,.98,.72),.19,.009,.009,IRON,Kit.METAL,5)
		m.taper(Vector3(-2.42,1.452,.72),.171,.046,.046,RED,Kit.CLOTH)
		_wheel(m,Vector3(-2.12,1.329,.72),.15,PI*.5)
	else:
		for s in [-1.,1.]:
			m.box(Vector3(2.+s*1.26,.69,-1.77),Vector3(.24,.52,.89),accent,Kit.CLOTH)
			m.box(Vector3(2.+s*1.26,.97,-1.77),Vector3(.253,.059,.91),WOOD,Kit.ASH)
		# Valve radio with a recessed speaker and an ivory tuning scale.
		m.box(Vector3(-2.8,1.08,.62),Vector3(.62,.47,.32),DARK,Kit.ASH)
		m.box(Vector3(-2.8,1.091,.793),Vector3(.55,.349,.041),CREAM,Kit.CLOTH)
		m.box(Vector3(-2.68,1.14,.828),Vector3(.26,.142,.028),GLASS,Kit.GLASS)
		m.fine_detail = true
		for i in 6:
			m.jamb(Vector3(-3.04+i*.039,1.104,.821),Vector3(.016,.29,.026),BRASS,Kit.METAL)
			m.box(Vector3(-2.78+i*.04,1.14,.847),Vector3(.008,.048,.011),CREAM)
		for k in 2: m.box(Vector3(-2.76+k*.157,1.,.836),Vector3(.061,.061,.066),IRON,Kit.METAL)
		m.fine_detail = false
	# A wall-mounted task light and conduit following the west wall.
	m.beam(Vector3(-3.83,1.28,.72),Vector3(-3.31,1.73,.72),.061,.061,BRASS)
	m.beam(Vector3(-3.31,1.73,.72),Vector3(-2.79,1.81,.72),.05,.05,BRASS)
	m.taper(Vector3(-2.79,1.58,.72),.25,.23,.084,accent,Kit.PAINT,12)
	m.box(Vector3(-2.79,1.57,.72),Vector3(.23,.045,.23),LAMP,Kit.LIGHT)

static func _wheel(m: Kit, pos: Vector3, radius: float, yaw := 0.):
	var old := m.pose
	m.pose = old*Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,PI*.5),pos)
	m.taper(Vector3.ZERO,.065,radius,radius,IRON,Kit.METAL,12)
	m.taper(Vector3.UP*.065,.007,radius,radius*.75,STEEL,Kit.METAL,12)
	for i in 3:
		var v := Vector3(sin(i*PI/3.),0,cos(i*PI/3.))*radius
		m.beam(Vector3.UP*.036-v,Vector3.UP*.036+v,.031,.038,IRON)
	m.pose = old

static func _grocery(m: Kit):
	m.lettering("КАССА",Vector3(0,2.48,-3.287),1.15,.31,LAMP,Kit.LIGHT)
	m.box(Vector3(-1.83,.52,1.44),Vector3(2.69,.897,.088),GLASS,Kit.PAINT)
	m.box(Vector3(-1.83,.89,1.498),Vector3(2.67,.064,.052),BRASS,Kit.METAL)
	for j in 7: m.jamb(Vector3(-2.99+j*.39,.48,1.5),Vector3(.044,.76,.043),WOOD,Kit.ASH)
	m.box(Vector3(-1.4,1.43,1.122),Vector3(.384,.167,.027),IRON,Kit.GLASS)
	m.lettering("22.37",Vector3(-1.4,1.43,1.142),.315,.11,LAMP,Kit.LIGHT)
	# A chromed grocery scale with a sloped tray beside the till.
	m.box(Vector3(-2.51,1.09,1.08),Vector3(.73,.121,.46),CREAM,Kit.METAL)
	m.taper(Vector3(-2.51,1.148,1.08),.219,.22,.12,STEEL,Kit.METAL)
	m.taper(Vector3(-2.51,1.353,1.08),.095,.23,.36,STEEL,Kit.METAL,12)
	m.taper(Vector3(-2.51,1.45,1.08),.016,.36,.012,CREAM,Kit.METAL,12)
	for s in [-1.,1.]: m.box(Vector3(2.+1.33*s,1.69,-2.63),Vector3(.08,1.79,.61),STEEL,Kit.METAL)
	for row in 3:
		var y := 1.08+row*.53
		m.box(Vector3(2.,y,-2.63),Vector3(2.69,.084,.61),WOOD,Kit.ASH)
		for j in 8:
			var x := .886+.316*j
			var paint: Color = [RED,GLASS,BRASS][(j/3+row)%3]
			m.taper(Vector3(x,y+.046,-2.52),.235,.093,.09,paint,Kit.GLASS)
			m.taper(Vector3(x,y+.281,-2.52),.08,.091,.044,paint,Kit.GLASS)
			m.taper(Vector3(x,y+.361,-2.52),.073,.042,.042,BRASS,Kit.METAL)
			m.fine_detail = true
			m.taper(Vector3(x,y+.097,-2.52),.122,.095,.094,CREAM,Kit.PAINT)
			m.fine_detail = false

static func _workbench(m: Kit):
	m.lettering("РЕМОНТ",Vector3(0,2.48,-3.287),1.25,.3,CREAM)
	# The imported vice and tool chest share this top with the pulley and reel.
	_wheel(m,Vector3(3.04,1.83,-3.16),.306)
	for layer in 7:
		m.taper(Vector3(1.93,.97+.039*layer,-2.73),.037,.193,.193,RED,Kit.OXIDE,12)
	for y in [.956,1.252]: m.taper(Vector3(1.93,y,-2.73),.026,.23,.23,DARK,Kit.ASH,12)
	m.box(Vector3(2.,2.52,-3.09),Vector3(2.86,.102,.53),STEEL,Kit.METAL)
	m.box(Vector3(2.,2.44,-2.94),Vector3(2.29,.072,.161),LAMP,Kit.LIGHT)
	for j in 3:
		m.box(Vector3(1.98,.275+.19*j,-2.49),Vector3(2.42,.173,.69),GLASS,Kit.PAINT)
		for s in [-1.,1.]:
			m.box(Vector3(1.98+s*.7,.29+.19*j,-2.117),Vector3(.32,.031,.073),STEEL,Kit.METAL)

static func slab(label: String) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .06
	var flat := label.begins_with("flat")
	var base := WOOD if flat else (GLASS if label=="shop" else RED)
	var finish := Kit.ASH if flat else Kit.PAINT
	m.box(Vector3.ZERO,Vector3(1.4,2.5,.18),base,finish)
	for i in 2:
		m.pose = Transform3D(Basis(Vector3.UP,PI*i),Vector3.ZERO)
		for y in [-.58,.49]:
			m.box(Vector3(0,y,.116),Vector3(1.19,.92,.076),DARK if flat else IRON,finish)
			m.box(Vector3(0,y,.155),Vector3(1.12,.84,.047),base,finish)
		m.box(Vector3(0,.58,.193),Vector3(.61,.284,.05),IRON,Kit.PAINT)
		m.lettering({"flat01":"01","flat02":"02","shop":"ВХОД","workshop":"ЦЕХ"}[label],Vector3(0,.58,.226),.5,.192,CREAM,Kit.PAINT)
		m.fine_detail = true
		var x := -.52 if i==0 else .52
		m.box(Vector3(x,-.17,.192),Vector3(.11,.25,.054),BRASS,Kit.METAL)
		m.box(Vector3(x,-.12,.243),Vector3(.056,.051,.094),BRASS,Kit.METAL)
		m.box(Vector3(x*.88,-.12,.298),Vector3(.206,.047,.044),BRASS,Kit.METAL)
		for side in [-1.,1.]:
			m.jamb(Vector3(.647*side,0,.116),Vector3(.069,2.36,.079),base,finish)
		m.fine_detail = false
	return m.bake()

# A station-style 31 cm wall clock with stamped checkpoints, brass hands
# and a sealed rear housing. Shallow enough to clear every existing suite.
static func _wall_set(m: Kit,label: String,accent: Color):
	var previous := m.pose
	m.pose = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(-.04,2.47,-3.294))
	m.taper(Vector3.ZERO,.063,.184,.18,IRON,Kit.METAL,24)
	m.taper(Vector3(0,.063,0),.012,.155,.155,CREAM,Kit.PAINT,24)
	for i in 12:
		var axis := Vector3(sin(i*PI/6.),0.,cos(i*PI/6.))
		m.beam(axis*.113+Vector3.UP*.077,axis*.145+Vector3.UP*.077,.011,.008,IRON,Kit.PAINT)
	var hub := Vector3.UP*.083
	m.beam(hub,hub+Vector3(-.071,0.,.039),.014,.013,DARK,Kit.METAL)
	m.beam(hub,hub+Vector3(.062,0.,.097),.009,.014,IRON,Kit.METAL)
	m.taper(hub,.013,.018,.018,BRASS,Kit.METAL,8)
	m.pose = previous
	# Porcelain ceiling rose and a cable laid along the rear cornice.
	m.taper(Vector3(0,3.018,0),.058,.113,.138,CREAM,Kit.PAINT,16)
	m.box(Vector3(0,3.048,-1.61),Vector3(.041,.035,3.25),STEEL,Kit.METAL)
	for side in [-1.,1.]:
		var pin := Vector3(side*.71,.823,-3.17)
		m.taper(pin,.087,.039,.039,BRASS,Kit.METAL,8)
		m.taper(pin+Vector3.UP*.079,.044,.096,.088,accent,Kit.PAINT,10)
	if label in ["Workshop","Shop"]:
		for x in [-.47,.47]:
			m.box(Vector3(x,2.929,0),Vector3(.016,.269,.016),STEEL,Kit.METAL)
		m.box(Vector3(0,2.805,0),Vector3(1.09,.085,.242),IRON,Kit.METAL)
		m.box(Vector3(0,2.752,0),Vector3(.99,.046,.197),LAMP,Kit.LIGHT)
