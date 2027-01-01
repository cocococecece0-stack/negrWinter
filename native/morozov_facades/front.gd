extends RefCounted
## First four storeys in the existing 20 m construction frame. Dispatch by
## actual district, independently of the overlapping brick/concrete batches.
const Kit = preload("res://native/architecture_mesh.gd")
const Parts = preload("res://native/morozov_facades/parts.gd")
const STONE := Color("cec4b1")
const ZINC := Color("536671")
const STEEL := Color("354753")
const PANE := Color("446373")
const SNOW := Color("e6edf5")
const PALETTE := [
	["783e32","477169","52687a","876541"], # Severny panel ends
	["833e2d","316765","516673","695342"], # station cornices
	["905337","76503b","4b605d","606e6a"], # foundry
	["426780","446e72","725a47","3e5661"], # quay
	["617b71","548e87","69818a","437379"], # campus
	["355c73","42586b","517689","425660"], # TV
	["9b552f","95482e","85543c","71513c"], # heat plant
	["536b74","52677a","326d70","355862"], # hangars
]

static func build(m: Kit, fronts, rows: int, district: int, scheme: int, face: int):
	var lib = fronts.winter.library
	var parts: Parts = lib.parts
	var mobile: bool = fronts.winter.mobile
	var variant := (scheme+face)%4
	var accent := Color(PALETTE[district][variant])
	var casing := Color("c9af90") if district==1 else Color("d2cbbc")
	var shop := (district==1 and variant%2==0) or (district in [4,5] and variant==(0 if district==4 else 2))
	var factory := district in [2,3,6,7]
	var office := district==5 or district==4
	var frame := accent.lightened(.12) if factory or office else casing
	var start := m.finishes.size()
	m.box(Vector3(0,.26,.052),Vector3(20.,.5,.14),STEEL,Parts.SANDSTONE)
	for edge in [-1.,1.]:
		_drain(m,parts,mobile or edge<0.,edge*9.58,rows)
	var door := 2+variant%2
	for row in rows:
		var y := row*3.15
		for bay in 6:
			var x := (bay-2.5)*20./6.
			if factory and bay in [2,3] and row<2:
				if bay==2 and row==0: _loading(m,district,variant,accent)
				continue
			if row==0 and bay==door:
				if office and not shop: _lobby(m,x,accent,district==5)
				else: fronts._door(m,x,accent,shop)
				continue
			# The scanned facade and the profile use the same six axes.
			var framed := row==0 and (bay==3-variant%2 if district==0 else bay in [1,4] or (shop and bay==3))
			if framed:
				var stone := district in [0,1,4]
				parts.surround(m,Vector3(x,1.607,0.),casing if stone else frame,stone)
			elif factory or office:
				_grid(m,x,y,frame,district)
			else:
				parts.stamp(m,mobile or row>0,"reveal",Vector3(x,y,0),casing,row>=2)
			# Wind-scoured end of the sill. No joint through the glass.
			var drift:=(bay*3+variant+row*7)%5
			var span:=2.41-.14*drift
			m.box(Vector3(x+(2.41-span)*(.47 if variant&1 else -.47),y+.766,.16),
				Vector3(span,.058+.013*drift,.388),SNOW,Kit.SNOW,Basis(Vector3.RIGHT,.074))
			if row>0 and bay in [1,4] and (district==0 or (district==1 and variant==1 and bay==1)):
				_balcony(m,parts,mobile or row>=2,x,y,accent,(row+bay+variant)%3==1)
		if factory and row==0:
			for s in [-1.,1.]:
				m.box(Vector3(s*6.69,y+3.08,.1),Vector3(6.76,.15,.28),casing,Kit.STONE)
		elif district in [1,2,3,6]:
			m.box(Vector3(0,y+3.08,.1),Vector3(20.3,.15,.28),casing,Kit.STONE)
		elif office:
			m.jamb(Vector3(0,y+2.93,.1),Vector3(20.,.44,.2),accent,Parts.SCREEN)
			m.jamb(Vector3(0,y+2.67,.11),Vector3(20.,.073,.36),ZINC,Parts.MULLION)
	if office:
		for i in range(1,6):
			if (district==5 and i in [2,4]) or (shop and i in [2,3,4]): continue
			var x := (i-3)*20./6.
			m.jamb(Vector3(x,rows*1.575,.19),Vector3(.135,rows*3.15,.5),casing,Parts.MULLION)
	# A weatherproof fuse box on the pier opposite the bench or loading rack.
	# Office piers project 440 mm. Mount the box on the face of the pier.
	m.fine_detail = true
	var service := Vector3((-20. if variant<2 else 20.)/3.,1.38,.529 if office else .089)
	var paint := ZINC if factory else casing.darkened(.22)
	m.jamb(service,Vector3(.398,.57,.212),STEEL,Kit.METAL)
	m.jamb(service+Vector3.BACK*.113,Vector3(.366,.535,.048),paint,Kit.PAINT)
	m.box(service+Vector3(0,.293,.049),Vector3(.438,.036,.296),ZINC,Kit.METAL,Basis(Vector3.RIGHT,.11))
	m.taper(service+Vector3(0,-.91,.049),.635,.022,.022,STEEL,Kit.OXIDE,6)
	m.jamb(service+Vector3(.126,-.057,.153),Vector3(.034,.095,.034),STEEL,Kit.METAL)
	for j in 3:
		var slot := service+Vector3(-.03,.075+.034*j,.142)
		m.strip(slot-Vector3.RIGHT*.101,slot+Vector3.RIGHT*.101,.013,Vector3.BACK,STEEL,Kit.METAL)
	m.fine_detail = false
	m.fine_detail=true
	preload("res://native/world/streets/north.gd").shopfront(m,variant,shop or office,accent)
	m.fine_detail=false
	Parts.tag(m,start,Parts.STREET)
	if shop:
		# A deep display return and a brass perimeter bead inside the
		# existing awning. Keep shelves, lettering and display unobstructed.
		m.fine_detail = true
		for side in [-1.,1.]:
			m.jamb(Vector3(1.66+1.17*side,1.34,.315),Vector3(.088,1.97,.35),Color("916137"),Kit.METAL)
			m.beam(Vector3(3.18*side,1.78,.085),Vector3(3.18*side,2.11,1.44),.054,.062,STEEL)
		m.box(Vector3(1.66,.638,.311),Vector3(2.46,.129,.45),accent,Kit.PAINT)
		m.box(Vector3(1.66,2.149,.393),Vector3(2.28,.042,.11),Color("ffbd75"),Kit.LIGHT)
		m.fine_detail = false
		fronts._shop(m,accent,variant)
	elif not factory and not office:
		var x := (door-2.5)*20./6.
		m.box(Vector3(x+1.51,2.19,.28),Vector3(.76,.5,.13),Color("2e4e65"),Kit.PAINT)
		m.lettering(["14","8","25","12"][variant],Vector3(x+1.51,2.19,.36),.59,.34,STONE,Kit.PAINT)
	# Furniture remains in its pre-existing palette and slot.
	var original: Color = [Color("8f4631"),Color("246566"),Color("556e84"),Color("7a463c")][variant]
	fronts._stoop(m,original,6.1 if variant<2 else -5.8,district,face)

static func _drain(m: Kit, parts: Parts, mobile: bool, x: float, rows: int):
	parts.stamp(m,mobile,"scupper",Vector3(x,0.,0.),ZINC)
	m.taper(Vector3(x,.91,.19),3.15*rows-.91,.082,.082,ZINC,Kit.METAL,7 if mobile else 10)
	m.fine_detail = true
	# Flush storm box below the scupper mouth. One continuous walking
	# surface, independent of the visible grate.
	var grate := Vector3(x,.014,.76)
	m.box(grate-Vector3.UP*.009,Vector3(.475,.018,.638),STEEL,Kit.METAL)
	for j in 6:
		var lip := grate+Vector3(0,.004,(j-2.5)*.091)
		m.strip(lip-Vector3.RIGHT*.218,lip+Vector3.RIGHT*.218,.037,Vector3.UP,ZINC,Kit.METAL)
	for i in range(0,rows,2):
		var cuff := Vector3(x,1.29+i*3.15,.19)
		m.taper(cuff,.087,.104,.101,STEEL,Kit.OXIDE,6)
		m.box(cuff+Vector3(0,.04,-.116),Vector3(.068,.078,.18),ZINC,Kit.METAL)
	m.fine_detail = false

static func _balcony(m: Kit, parts: Parts, mobile: bool, x: float, y: float, paint: Color, enclosed: bool):
	m.box(Vector3(x,y+.14,.61),Vector3(2.85,.21,1.23),STONE)
	parts.stamp(m,mobile,"parapet",Vector3(x,y,0),paint,y>=6.29)
	if enclosed:
		m.box(Vector3(x,y+1.81,1.18),Vector3(2.64,1.49,.08),PANE,Kit.GLASS)
		for side in [-1.,1.]:
			m.box(Vector3(x+side*1.292,y+1.81,.58),Vector3(.065,1.49,1.16),PANE,Kit.GLASS)
		for j in 4:
			m.jamb(Vector3(x+(j-1.5)*.883,y+1.79,1.236),Vector3(.066,1.63,.11),STONE,Parts.MULLION)
		m.box(Vector3(x,y+2.59,.62),Vector3(2.82,.12,1.45),SNOW,Kit.SNOW)
		m.fine_detail = true
		m.jamb(Vector3(x,y+2.22,1.23),Vector3(2.65,.051,.066),STONE,Parts.MULLION)
	else:
		m.fine_detail = true
		for j in 4:
			m.jamb(Vector3(x+j*.86-1.29,y+.67,1.238),Vector3(.044,1.,.06),STEEL,Kit.METAL)
	# Blender parapets finish at 1.092 m in every tier. Seat the snow
	# on the lip and keep the inner edge outside the closed glazing.
	var ledge := 1.27 if enclosed else 1.21
	m.box(Vector3(x,y+1.131,ledge),Vector3(2.76,.095,.096 if enclosed else .17),SNOW,Kit.SNOW)
	m.fine_detail = false

static func _grid(m: Kit, x: float, y: float, tint: Color, district: int):
	var post := .116 if district in [2,6] else .081
	for s in [-1.,1.]:
		m.jamb(Vector3(x+s*1.108,y+1.607,.09),Vector3(post,1.85,.214),tint,Parts.MULLION)
	m.jamb(Vector3(x,y+2.504,.096),Vector3(2.31,.096,.23),tint,Parts.MULLION)
	m.jamb(Vector3(x,y+.673,.122),Vector3(2.43,.136,.39),ZINC,Kit.METAL)
	# One set of mullions lies in the parallax glass. Double geometry at
	# a different depth produced two dark bars in raking night views.

static func _loading(m: Kit, district: int, variant: int, tint: Color):
	# One two-storey portal, inset between the existing outer piers.
	var h := 5.64 if district==7 else 5.16 if district==3 else 4.88
	var w := 6.18 if district==7 else 5.71
	m.jamb(Vector3(0,h*.5,.042),Vector3(w+.3,h+.14,.142),STEEL,Parts.MULLION)
	for s in [-1.,1.]:
		m.jamb(Vector3(s*(w*.25+.026),h*.5,.13),Vector3(w*.5-.066,h,.114),tint,Parts.SHUTTER)
		m.jamb(Vector3(s*(w*.5+.06),h*.5,.218),Vector3(.141,h+.15,.47),ZINC,Parts.MULLION)
		m.jamb(Vector3(s*w*.25,h-.78,.222),Vector3(w*.41,.64,.09),PANE,Kit.GLASS)
		for k in 4:
			m.jamb(Vector3(s*w*(.045+.41*k/3.),h-.78,.276),Vector3(.069,.68,.07),STEEL,Parts.MULLION)
		if district in [2,6]:
			m.beam(Vector3(s*.12,.24,.221),Vector3(s*(w*.5-.13),h-1.36,.221),.126,.083,ZINC,Kit.OXIDE)
		elif variant%2:
			for k in range(1,5):
				m.jamb(Vector3(s*w*.25,k*.83,.21),Vector3(w*.49,.058,.078),ZINC,Kit.METAL)
	m.jamb(Vector3(0,h+.095,.154),Vector3(w+.59,.27,.57),tint,Parts.MULLION)
	m.box(Vector3(0,h+.34,.66),Vector3(w+.67,.126,1.41),ZINC,Parts.CANOPY)
	m.jamb(Vector3(0,h+.33,1.384),Vector3(w+.71,.237,.097),tint,Kit.METAL)
	# Triangulated knee brackets, runners and steel impact plates.
	m.fine_detail = true
	for side in [-1.,1.]:
		var x: float = side*(w*.5+.19)
		m.beam(Vector3(x,h-1.04,.216),Vector3(x,h+.275,1.256),.098,.098,STEEL)
		m.jamb(Vector3(x,h*.5,.17),Vector3(.126,h+.58,.56),STEEL,Parts.MULLION)
		m.jamb(Vector3(x,.48,.282),Vector3(.28,1.01,.43),Color("ae7334"),Kit.PAINT)
		for y in [.26,.62]:
			m.jamb(Vector3(x,y,.502),Vector3(.28,.139,.027),STEEL,Kit.METAL)
		m.box(Vector3(.128*side,1.23,.254),Vector3(.079,.52,.115),ZINC,Kit.METAL)
		m.jamb(Vector3(w*.25*side,.315,.201),Vector3(w*.49,.546,.096),STEEL,Kit.OXIDE)
	if district in [2,6]:
		m.taper(Vector3(-4.82,0.,.353),h+.41,.141,.141,tint,Kit.OXIDE,8)
		for y in [.45,2.8,h+.22]:
			m.box(Vector3(-4.82,y,.256),Vector3(.355,.092,.524),STEEL,Kit.METAL)
	m.fine_detail = false

static func _lobby(m: Kit, x: float, tint: Color, tv: bool):
	m.jamb(Vector3(x,1.35,.06),Vector3(2.84,2.73,.15),STEEL,Parts.MULLION)
	m.jamb(Vector3(x,1.33,.14),Vector3(2.65,2.61,.104),PANE,Kit.GLASS)
	for i in range(-2,3):
		m.jamb(Vector3(x+i*.661,1.33,.222),Vector3(.073,2.63,.124),tint,Parts.MULLION)
	for y in [.18,2.21]:
		m.jamb(Vector3(x,y,.213),Vector3(2.73,.087,.133),tint,Parts.MULLION)
	m.box(Vector3(x,2.703,.77),Vector3(3.44 if tv else 3.16,.127,1.63),tint,Parts.CANOPY)
	for s in [-1.,1.]:
		m.beam(Vector3(x+s*1.41,2.67,1.48),Vector3(x+s*1.41,3.37,0.),.046,.046,ZINC,Kit.METAL)
