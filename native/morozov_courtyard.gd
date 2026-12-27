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

static func stair(parent: Node3D):
	var m := Kit.new()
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
		m.box(Vector3(0,y+2.55,6.82),Vector3(1.12,.08,.24),LAMP,Kit.LIGHT)
	# The old landings ended in mid-air. Tie them to the roof by a truss.
	m.box(Vector3(0,13.33,4.73),Vector3(5.24,.32,7.32),GREEN,Kit.PAINT)
	m.box(Vector3(0,13.56,4.73),Vector3(5.32,.15,7.41),SNOW,Kit.SNOW)
	for side in [-1.,1.]:
		m.beam(Vector3(2.36*side,12.63,7.75),Vector3(2.36*side,13.19,8.32),.1,.14,IRON)
	m.box(Vector3(0,3.08,8.45),Vector3(3.13,.16,1.48),IRON,Kit.METAL)
	m.box(Vector3(0,3.22,8.45),Vector3(3.21,.13,1.51),SNOW,Kit.SNOW)
	m.box(Vector3(0,2.98,8.73),Vector3(1.52,.07,.15),LAMP,Kit.LIGHT)
	for side in [-1.,1.]:
		m.beam(Vector3(2.25*side,2.5,7.88),Vector3(1.36*side,3.05,8.85),.09,.1,IRON)
	var shadow := Kit.new()
	shadow.box(Vector3(0,13.42,4.73),Vector3(5.3,.46,7.4),GREEN)
	shadow.box(Vector3(0,3.14,8.45),Vector3(3.2,.29,1.5),IRON)
	for side in [-1.,1.]:
		for z in [3.08,7.67]:
			shadow.box(Vector3(2.37*side,7.,z),Vector3(.27,14.2,.31),PANEL)
	for i in 4:
		shadow.box(Vector3(0,1.84+i*2.9,7.84),Vector3(4.54,.89,.19),PANEL)
	Kit.place(parent,m.bake(),"StairEnclosure",108.,shadow.bake(true))

static func wings(parent: Node3D):
	var m := Kit.new()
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
			m.pose = Transform3D.IDENTITY
	Kit.place(parent,m.bake(),"WinterFronts",110.)
