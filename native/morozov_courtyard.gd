extends RefCounted
## Non-colliding casing around the two open flights. The gap below the first
## landing, doors and both sides of the ground-floor route stay clear.
const Kit = preload("res://native/architecture_mesh.gd")
const PANEL = Color("bcb6a8")
const GREEN = Color("3f696a")
const IRON = Color("45535a")
const RUST = Color("964f35")
const SNOW = Color("e1eff6")
const LAMP = Color("ffbd70")
const ENAMEL = Color("244768")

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
		m.box(Vector3(0,y+.39,7.84),Vector3(4.54,.89,.19),PANEL)
		m.box(Vector3(0,y+.83,7.96),Vector3(4.74,.095,.32),IRON,Kit.METAL)
		m.box(Vector3(0,y+.92,7.96),Vector3(4.69,.085,.31),SNOW,Kit.SNOW)
		m.box(Vector3(0,y+2.7,7.86),Vector3(4.58,.24,.19),GREEN,Kit.PAINT)
		for j in 5:
			var x := (j-2)*.866
			# A central open light and a band of green wired glass on either side.
			if j!=2:
				m.box(Vector3(x,y+1.74,7.74),Vector3(.84,1.65,.06),Color("3c626e"),Kit.GLASS)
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
	m.box(Vector3(0,3.08,8.45),Vector3(3.13,.16,1.48),IRON,Kit.METAL)
	m.box(Vector3(0,3.22,8.45),Vector3(3.21,.13,1.51),SNOW,Kit.SNOW)
	m.box(Vector3(0,2.98,8.73),Vector3(1.52,.07,.15),LAMP,Kit.LIGHT)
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
				m.box(Vector3(0,3.15,0),Vector3(span,.21,.23),GREEN,Kit.PAINT)
				m.box(Vector3(0,3.3,.04),Vector3(span,.09,.24),SNOW,Kit.SNOW)
				for i in [-1.,1.]:
					var cx: float = i*span*.278
					for y in [1.69,4.66]:
						m.box(Vector3(cx,y,.009),Vector3(1.97,1.62,.08),IRON,Kit.METAL)
						var warm: bool = (side<0.)==(i<0.) and y>3.
						m.box(Vector3(cx,y,.063),Vector3(1.75,1.39,.04),Color("b8733a") if warm else Color("2b4353"),Kit.LIGHT if warm else Kit.GLASS)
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
	m.fine_detail = true
	for side in [-1.,1.]:
		for j in 2:
			var y := 1.13+.41*j
			var x: float = side*2.12
			m.box(Vector3(x,y,.17),Vector3(1.67,.058,.16),PANEL)
			for k in 5:
				var tint := accent if (j+k)%3 else Color("c69350")
				m.box(Vector3(x+.285*(k-2),y+.15,.18),Vector3(.22,.24,.08),tint,Kit.PAINT)
		m.box(Vector3(side*2.12,2.27,.13),Vector3(1.58,.044,.08),LAMP,Kit.LIGHT)
	m.fine_detail = false
