extends RefCounted
## Non-colliding casing around the two open flights. The gap below the first
## landing, doors and both sides of the ground-floor route stay clear.
const Kit = preload("res://native/architecture_mesh.gd")
const PANEL = Color("bcb6a8")
const GREEN = Color("36625f")
const IRON = Color("303e46")
const RUST = Color("964f35")
const SNOW = Color("e1eff6")
const LAMP = Color("ffbd70")
const ENAMEL = Color("244768")

# Keep the two existing draws. Glass boxes carry a local 0..1 aperture
# and a stable room number on both large faces, even on rotated wings.
static func _pane(m: Kit, p: Vector3, size: Vector3, kind: int, seed: int):
	var first := m.finishes.size()
	m.box(p,size,Color("314954"),Kit.GLASS)
	for i in 8:
		var u := .875 if i%4 in [1,2] else .125
		var v := 1. if i%4>1 else 0.
		m.finishes[first+i] = Vector2(kind+u,16.*(10+posmod(seed,8))+v)

static func finish(scene, mode: int):
	var stair_mesh := scene.get_node("Stairwell/StairEnclosure") as MeshInstance3D
	var mat := stair_mesh.material_override as ShaderMaterial
	if not mat:
		mat = ShaderMaterial.new()
		mat.shader = preload("res://native/morozov_facades/trim.gdshader")
		var shared := preload("res://native/architecture_trim.tres")
		for key in ["plaster","plaster_n","plaster_arm","metal","metal_n","metal_arm"]:
			mat.set_shader_parameter(key,shared.get_shader_parameter(key))
		var source := preload("res://native/morozov_facades/library.gd").new()
		for key in ["reflection","water_spots","room_sheet"]:
			mat.set_shader_parameter(key,source.rooms() if key=="room_sheet" else source.texture(key))
		for channel in ["diffuse","nor_gl","arm"]:
			var name: String = "cladding_"+channel
			mat.set_shader_parameter(name,source.texture(name))
		stair_mesh.material_override = mat
		scene.get_node("Interiors/WinterFronts").material_override = mat
	mat.set_shader_parameter("night",float(mode==1))

static func stair(parent: Node3D):
	var m := Kit.new()
	m.lod_error = .128
	for side in [-1.,1.]:
		for z in [3.08,7.67]:
			m.box(Vector3(2.37*side,7.,z),Vector3(.27,14.2,.31),PANEL)
			m.box(Vector3(2.37*side,.54,z),Vector3(.4,1.23,.44),GREEN,Kit.PAINT)
		# Downspouts and clamps beside the opening.
		m.taper(Vector3(2.36*side,.28,7.96),13.87,.076,.076,IRON,Kit.METAL)
		m.beam(Vector3(2.36*side,.34,7.96),Vector3(2.36*side,.09,8.24),.14,.14,IRON)
		for floor_id in 4:
			var y := 1.45+floor_id*2.9
			m.box(Vector3(2.36*side,y+.3,7.96),Vector3(.25,.06,.19),RUST,Kit.METAL)
			m.box(Vector3(2.37*side,y+.34,5.38),Vector3(.17,.79,4.46),GREEN,Kit.PAINT)
			m.box(Vector3(2.37*side,y+.76,5.38),Vector3(.23,.07,4.57),SNOW,Kit.SNOW)
			for z in [4.18,5.36,6.54]:
				m.box(Vector3(2.37*side,y+1.75,z),Vector3(.12,2.,.1),IRON,Kit.METAL)
			m.beam(Vector3(side*2.34,y-.84,7.68),Vector3(side*1.32,y-.09,7.68),.14,.18,IRON)
	for floor_id in 4:
		var y := 1.45+floor_id*2.9
		# Ribbed concrete string with a folded drip and dark joints.
		_fascia(m,2.26,y+.747,7.951,PANEL)
		m.box(Vector3(0,y+.39,7.84),Vector3(4.54,.89,.19),PANEL)
		m.box(Vector3(0,y+.83,7.96),Vector3(4.74,.095,.32),IRON,Kit.METAL)
		m.box(Vector3(0,y+.92,7.96),Vector3(4.69,.085,.31),SNOW,Kit.SNOW)
		m.box(Vector3(0,y+2.7,7.86),Vector3(4.58,.24,.19),GREEN,Kit.PAINT)
		for j in 5:
			var x := (j-2)*.866
			# A central open light and a band of green wired glass on either side.
			if j!=2:
				_pane(m,Vector3(x,y+1.74,7.74),Vector3(.84,1.65,.06),23,5*floor_id+j)
				m.fine_detail = true
				m.jamb(Vector3(x-.368,y+1.74,7.814),Vector3(.037,1.57,.08),RUST if j==1 and floor_id==1 else GREEN,Kit.PAINT)
				m.jamb(Vector3(x,y+.987,7.82),Vector3(.74,.044,.11),IRON,Kit.METAL)
				m.fine_detail = false
			if j!=2:
				m.fine_detail = true
				m.jamb(Vector3(x+.364,y+1.74,7.819),Vector3(.039,1.57,.081),GREEN,Kit.PAINT)
				m.fine_detail = false
			m.box(Vector3(x-.43,y+1.74,7.87),Vector3(.069,1.72,.11),IRON,Kit.METAL)
		m.box(Vector3(2.16,y+1.74,7.87),Vector3(.07,1.72,.11),IRON,Kit.METAL)
		m.box(Vector3(0,y+2.03,7.87),Vector3(4.48,.07,.11),IRON,Kit.METAL)
		# Pressed panel seams, visible fasteners and an ice-catching drip.
		m.fine_detail = true
		for j in [-1.,1.]:
			m.box(Vector3(j*.729,y+.391,7.947),Vector3(.024,.875,.025),IRON,Kit.METAL)
			m.box(Vector3(j*1.473,y+.297,7.95),Vector3(1.28,.092,.048),GREEN,Kit.PAINT)
			for h in [.076,.694]:
				m.box(Vector3(j*2.068,y+h,7.957),Vector3(.052,.05,.041),IRON,Kit.METAL)
			for hinge in [1.26,2.28]:
				m.taper(Vector3(j*1.296,y+hinge,7.93),.15,.035,.035,RUST,Kit.OXIDE,6)
		m.box(Vector3(0,y+.774,7.964),Vector3(4.46,.041,.19),IRON,Kit.METAL)
		m.fine_detail = false
		m.box(Vector3(0,y+2.55,6.82),Vector3(1.12,.08,.24),LAMP,Kit.LIGHT)
	# The old landings ended in mid-air. Tie them to the roof by a truss.
	m.box(Vector3(0,13.33,4.73),Vector3(5.24,.32,7.32),GREEN,Kit.PAINT)
	m.box(Vector3(0,13.56,4.73),Vector3(5.32,.15,7.41),SNOW,Kit.SNOW)
	for side in [-1.,1.]:
		m.beam(Vector3(2.36*side,12.63,7.75),Vector3(2.36*side,13.19,8.32),.1,.14,IRON)
	_fascia(m,1.614,3.115,9.222,IRON)
	m.box(Vector3(0,3.08,8.45),Vector3(3.13,.16,1.48),IRON,Kit.METAL)
	m.box(Vector3(0,3.22,8.45),Vector3(3.21,.13,1.51),SNOW,Kit.SNOW)
	m.box(Vector3(0,2.98,8.73),Vector3(1.52,.07,.15),LAMP,Kit.LIGHT)
	m.fine_detail = true
	# Standing seams on the soffit and a returned gutter under the lip.
	for k in range(-3,4):
		m.jamb(Vector3(k*.453,2.985,8.45),Vector3(.032,.052,1.44),IRON,Kit.METAL)
	m.jamb(Vector3(0,2.981,9.174),Vector3(3.16,.054,.127),IRON,Kit.METAL)
	for side in [-1.,1.]:
		m.box(Vector3(2.37*side,.187,7.67),Vector3(.52,.55,.54),IRON,Kit.METAL)
		m.box(Vector3(2.37*side,.48,7.67),Vector3(.5,.046,.52),PANEL)
		for k in range(1,4):
			var y := 1.45+k*2.9
			m.jamb(Vector3(side*1.375,y+.72,8.019),Vector3(1.66,.054,.114),IRON,Kit.METAL)
			m.jamb(Vector3(side*1.375,y+.051,8.019),Vector3(1.66,.073,.114),IRON,Kit.METAL)
			m.jamb(Vector3(side*2.153,y+.38,8.018),Vector3(.067,.67,.115),IRON,Kit.METAL)
	m.fine_detail = false
	# A municipal plate on the concrete landing. Nothing across the opening.
	m.box(Vector3(0,1.85,7.97),Vector3(3.01,.59,.11),SNOW,Kit.PAINT)
	m.box(Vector3(0,1.85,8.036),Vector3(2.94,.52,.04),ENAMEL,Kit.PAINT)
	m.lettering("СЕВЕРНАЯ  12",Vector3(0,1.85,8.067),2.69,.34,SNOW,Kit.PAINT)
	for j in 6:
		m.box(Vector3(j*.49-1.225,3.08,9.19),Vector3(.475,.18,.08),GREEN if j%2 else PANEL,Kit.PAINT)
	for side in [-1.,1.]:
		m.beam(Vector3(2.25*side,2.5,7.88),Vector3(1.36*side,3.05,8.85),.09,.1,IRON)
		for floor_id in 3:
			var y := 4.74+floor_id*2.9
			m.box(Vector3(1.35*side,y,7.97),Vector3(1.56,.67,.095),GREEN if floor_id!=1 else RUST,Kit.PAINT)
			m.fine_detail = true
			for i in 4:
				m.jamb(Vector3((.76+.39*i)*side,y,8.03),Vector3(.034,.66,.05),PANEL)
			m.fine_detail = false
	# Rolled edge at the landing and exposed runners under each flight.
	for side in [-1.,1.]:
		var root := Vector3(2.205*side,.122,7.91)
		m.taper(root,.36,.093,.064,IRON,Kit.METAL)
		m.beam(root+Vector3.UP*.318,root+Vector3(-.48*side,1.018,0),.075,.108,IRON)
		for storey in 4:
			var p := Vector3(2.196*side,1.14+storey*2.9,7.955)
			m.jamb(p+Vector3.UP*1.447,Vector3(.106,2.89,.077),IRON,Kit.METAL)
			m.fine_detail = true
			for y in [.16,1.65,2.71]:
				m.taper(p+Vector3(-.039*side,y,.059),.05,.023,.023,RUST,Kit.OXIDE,6)
			m.fine_detail = false
	_vestibule(m)
	var shadow := Kit.new()
	shadow.box(Vector3(0,13.42,4.73),Vector3(5.3,.46,7.4),GREEN)
	shadow.box(Vector3(0,3.14,8.45),Vector3(3.2,.29,1.5),IRON)
	for side in [-1.,1.]:
		for z in [3.08,7.67]:
			shadow.box(Vector3(2.37*side,7.,z),Vector3(.27,14.2,.31),PANEL)
	for i in 4:
		shadow.box(Vector3(0,1.84+i*2.9,7.84),Vector3(4.54,.89,.19),PANEL)
	Kit.place(parent,m.bake(),"StairEnclosure",108.,shadow.bake(true))

static func _fascia(m: Kit, radius: float, y: float, z: float, tint: Color):
	var profile := [Vector2(.0,-.127),Vector2(.062,-.123),Vector2(.092,-.084),Vector2(.103,-.011),Vector2(0.,.024)]
	var width := Vector3.RIGHT*radius*2.
	for i in profile.size()-1:
		var a := Vector3(-radius,y+profile[i].y,z+profile[i].x)
		var b := Vector3(-radius,y+profile[i+1].y,z+profile[i+1].x)
		m.face(a,a+width,b+width,b,tint.darkened(.21 if i==0 else 0.),Kit.METAL)

static func _vestibule(m: Kit):
	# The existing north door has 1.60 m clear width and a 2.25 m lintel.
	m.pose = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,-6.55))
	m.box(Vector3(0,3.07,-1.72),Vector3(3.71,.16,5.67),GREEN,Kit.PAINT)
	m.box(Vector3(0,3.21,-1.72),Vector3(3.79,.15,5.74),SNOW,Kit.SNOW)
	m.box(Vector3(0,2.96,.84),Vector3(1.45,.06,.21),LAMP,Kit.LIGHT)
	m.box(Vector3(0,2.61,.06),Vector3(2.02,.51,.11),ENAMEL,Kit.PAINT)
	m.lettering("ПОДЪЕЗД  2",Vector3(0,2.61,.129),1.8,.33,SNOW,Kit.PAINT)
	for side in [-1.,1.]:
		m.beam(Vector3(1.53*side,2.37,0),Vector3(1.53*side,3.,.94),.067,.11,IRON)
		m.box(Vector3(1.23*side,1.15,.03),Vector3(.81,2.36,.12),GREEN,Kit.PAINT)
		m.box(Vector3(1.23*side,1.61,.12),Vector3(.63,.99,.09),IRON,Kit.METAL)
		m.box(Vector3(1.23*side,1.61,.18),Vector3(.52,.87,.06),Color("436976"),Kit.GLASS)
		m.box(Vector3(1.23*side,1.76,.225),Vector3(.55,.046,.042),PANEL)
		m.box(Vector3(.855*side,1.22,.16),Vector3(.103,2.45,.17),IRON,Kit.METAL)
		m.box(Vector3(1.66*side,.52,-2.26),Vector3(.11,1.17,4.58),GREEN,Kit.PAINT)
	m.box(Vector3(1.02,1.36,.26),Vector3(.18,.36,.08),IRON,Kit.METAL)
	m.box(Vector3(1.02,1.46,.31),Vector3(.105,.045,.02),LAMP,Kit.LIGHT)
	m.pose = Transform3D.IDENTITY

static func wings(parent: Node3D):
	preload("res://native/morozov_street_kit.gd").yard(parent)
	var m := Kit.new()
	m.lod_error = .16
	for side in [-1.,1.]:
		for z in [-4.,5.]:
			var x: float = side*15.
			m.box(Vector3(x,6.04,z),Vector3(8.61,.28,7.67),IRON,Kit.METAL)
			m.box(Vector3(x,6.28,z),Vector3(8.72,.25,7.79),SNOW,Kit.SNOW)
			m.box(Vector3(x,6.89,z-1.6),Vector3(1.05,1.12,.84),PANEL)
			m.box(Vector3(x,7.5,z-1.6),Vector3(1.34,.13,1.),SNOW,Kit.SNOW)
			for face in 4:
				var basis := Basis(Vector3.UP,face*PI*.5)
				m.pose = Transform3D(basis,Vector3(x,0,z)+basis.z*(3.63 if face%2==0 else 4.13))
				var span := 8.22 if face%2==0 else 7.3
				_skin(m,span,face==0,side>0.,z>0.)
				_fascia(m,span*.5,5.98,.195,IRON)
				m.box(Vector3(0,3.15,0),Vector3(span,.21,.23),GREEN,Kit.PAINT)
				m.box(Vector3(0,3.3,.04),Vector3(span,.09,.24),SNOW,Kit.SNOW)
				for i in [-1.,1.]:
					var cx: float = i*span*.278
					for y in [1.69,4.66]:
						m.box(Vector3(cx,y,.009),Vector3(1.97,1.62,.08),IRON,Kit.METAL)
						var warm: bool = (i>0. or face%2==1) and y>3.
						var retail: bool = side>0. and face in [0,3] and y<3.
						_pane(m,Vector3(cx,y,.063),Vector3(1.75,1.39,.04),26 if retail else (25 if warm else 24),int(x+z+y+i)+face)
						# Solid lintel and side returns leave a recess behind the sash.
						m.fine_detail = true
						for edge in [-.93,.93]:
							m.jamb(Vector3(cx+edge,y,.092),Vector3(.116,1.63,.257),PANEL)
						m.box(Vector3(cx,y+.789,.128),Vector3(2.11,.148,.356),PANEL)
						m.fine_detail = false
						m.box(Vector3(cx+.25,y,.104),Vector3(.08,1.45,.07),PANEL)
						m.box(Vector3(cx,y+.29,.103),Vector3(1.8,.07,.07),PANEL)
						m.box(Vector3(cx,y-.84,.14),Vector3(2.15,.12,.35),SNOW,Kit.SNOW)
					m.box(Vector3(i*span*.466,2.89,.055),Vector3(.16,6.,.22),PANEL)
				if face==0:
					m.box(Vector3(0,2.8,.36),Vector3(2.7,.14,1.35),GREEN,Kit.PAINT)
					m.box(Vector3(0,2.93,.36),Vector3(2.74,.11,1.35),SNOW,Kit.SNOW)
					m.box(Vector3(0,2.71,.91),Vector3(1.14,.06,.1),LAMP,Kit.LIGHT)
					if side<0:
						m.box(Vector3(1.28,2.32,.19),Vector3(.58,.52,.08),ENAMEL,Kit.PAINT)
						m.lettering("10" if z<0 else "8",Vector3(1.28,2.32,.25),.45,.34,SNOW,Kit.PAINT)
				if side>0 and face in [0,3]:
					_workshop(m,z>0.)
			m.pose = Transform3D.IDENTITY
	Kit.place(parent,m.bake(),"WinterFronts",110.)

static func _workshop(m: Kit, repair: bool):
	preload("res://native/morozov_street_kit.gd").window(m,repair)
	var accent := RUST if repair else GREEN
	m.box(Vector3(0,3.27,.19),Vector3(5.96,.76,.44),accent,Kit.PAINT)
	m.box(Vector3(0,3.68,.23),Vector3(6.15,.1,.61),SNOW,Kit.SNOW)
	m.lettering("МАСТЕРСКАЯ" if repair else "ПРОДУКТЫ",Vector3(0,3.28,.433),5.45,.52,LAMP)

# Stone sills and folded sheet copings flank the real door opening.
# The shop and the two flats retain their own walkable room shells.
static func _skin(m: Kit, width: float, entry: bool, retail: bool, north: bool):
	var stone := Color("908779")
	var panel := Color("82635e") if retail else Color("988e7b")
	if not north: panel = Color("849792") if retail else Color("b6b4a2")
	var half := width*.5
	var start := 1. if entry else 0.
	for side in [-1.,1.]:
		var a: float = minf(side*start,side*half)
		var b: float = maxf(side*start,side*half)
		_sheet(m,a,b,-.09,.54,.023,IRON,0)
		_sheet(m,a,b,.54,3.15,.006,panel,27)
		_sheet(m,a,b,3.15,5.97,.006,panel,27)
		if entry:
			m.jamb(Vector3(side*.941,1.285,.08),Vector3(.13,2.57,.18),IRON,Kit.METAL)
		var p := Vector3(side*(half-.265),.05,.153)
		m.taper(p,5.86,.052,.052,IRON,Kit.METAL)
		m.fine_detail = true
		for y in [.39,2.83,5.28]:
			m.taper(p+Vector3.UP*y,.045,.067,.067,RUST,Kit.METAL)
		m.fine_detail = false
	if entry: _sheet(m,-1.,1.,2.61,5.97,.006,panel,27)
	# Sloped runout and the rolled zinc lip catch different parts of the sky.
	for section in [[.53,.0,.557,.086],[.557,.086,.6,0.],[5.74,0.,5.84,.192],[5.84,.192,5.94,.192]]:
		var a := Vector3(-half,section[0],section[1])
		var d := Vector3(-half,section[2],section[3])
		var w := Vector3.RIGHT*width
		m.face(a,a+w,d+w,d,stone,Kit.METAL)

static func _sheet(m: Kit, x1: float, x2: float, y1: float, y2: float, z: float, paint: Color, kind: int):
	m.face(Vector3(x1,y1,z),Vector3(x2,y1,z),Vector3(x2,y2,z),Vector3(x1,y2,z),paint,kind)
