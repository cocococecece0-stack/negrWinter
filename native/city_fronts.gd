extends RefCounted
## One reusable mesh per street corner style. Two elevations share a draw.
## Base meshes, active interiors, colliders and the skyline survive the LOD.
const Kit = preload("res://native/architecture_mesh.gd")
const IVORY = Color("d5cdbb")
const STEEL = Color("334654")
const COPPER = Color("c28b54")
const TEAL = Color("246566")
const JADE = Color("287374")
const RED = Color("9c3629")
const GOLD = Color("e6b764")
const SNOW = Color("e6edf5")
const AMBER = Color("ffc87e")
var cache := {}

func decorate(body: Node3D, blocks: Array, district: int):
	for block in blocks:
		var p: Vector3 = block[0]
		var size: Vector3 = block[1]
		var base := p.y-size.y*.5
		if base>6.1 or size.x<15.: continue # rooftop setbacks
		# Keep the existing arcade, galleries, ports and their doorways clear.
		var open := base>1.
		var brick := district in [1,2,3,6]
		var family := 3 if district==9 else 2 if district==8 else 1 if brick else 0
		var rows := mini(4,roundi((p.y+size.y*.5+.09)/3.15))
		var variant := posmod(roundi(body.position.x*.01+body.position.z*.01)+int(p.x>0.)+int(p.z<0.),2)
		var key := Vector4i(family,rows,int(open),variant)
		if not cache.has(key):
			var m := Kit.new()
			for face in 2:
				var basis := Basis(Vector3.UP,face*PI*.5)
				m.pose = Transform3D(basis,basis.z*10.)
				if district<8: _winter(m,rows,brick,variant)
				else: _highrise(m,family==3,open,variant)
			cache[key] = m.bake()
		var node := Kit.place(body,cache[key],"StreetCorner",76. if district<8 else 83.)
		var orient := (0 if p.x<0. else 3) if p.z<0. else (1 if p.x<0. else 2)
		# Scale in parent axes after rotating, so a rectangular footprint fits
		# exactly even if the short elevation faces the other street.
		node.transform = Transform3D(Basis.from_scale(Vector3(size.x*.05,1.,size.z*.05))*Basis(Vector3.UP,orient*PI*.5),Vector3(p.x,-.09,p.z))

func _winter(m: Kit, rows: int, brick: bool, variant: int):
	var accent := Color("815341") if brick else (TEAL if variant else Color("5c6878"))
	var casing := Color("c1a68c") if brick else IVORY
	m.box(Vector3(0,.26,.052),Vector3(20.,.5,.14),STEEL)
	for edge in [-1.,1.]:
		m.taper(Vector3(edge*9.58,.15,.18),rows*3.15,.092,.092,STEEL,Kit.METAL)
	for row in rows:
		var y := row*3.15
		for bay in 6:
			var x := (bay-2.5)*20./6.
			if row==0 and bay==2+variant:
				_door(m,x,accent)
				continue
			# Returns flank the very same aperture as the procedural distant wall.
			for side in [-1.,1.]:
				m.box(Vector3(x+side*1.14,y+1.61,.07),Vector3(.098,1.88,.18),casing)
			m.box(Vector3(x,y+2.54,.08),Vector3(2.43,.16,.25),casing)
			m.box(Vector3(x,y+.67,.12),Vector3(2.47,.16,.41),STEEL,Kit.METAL)
			m.box(Vector3(x,y+.765,.16),Vector3(2.49,.07,.4),SNOW,Kit.SNOW)
			if row>0 and (bay==1 or bay==4) and not brick:
				m.box(Vector3(x,y+.14,.61),Vector3(2.85,.21,1.23),IVORY)
				m.box(Vector3(x,y+.59,1.18),Vector3(2.75,.74,.09),accent,Kit.PAINT)
				for j in 7:
					m.box(Vector3(x+j*.44-1.32,y+.7,1.25),Vector3(.05,.96,.06),STEEL,Kit.METAL)
				for side in [-1.,1.]:
					m.box(Vector3(x+side*1.34,y+.74,.61),Vector3(.075,.8,1.2),accent,Kit.PAINT)
				m.box(Vector3(x,y+1.18,1.21),Vector3(2.9,.095,.17),SNOW,Kit.SNOW)
		if brick: m.box(Vector3(0,y+3.08,.1),Vector3(20.3,.15,.28),casing)

func _door(m: Kit, x: float, accent: Color):
	m.box(Vector3(x,1.38,.09),Vector3(2.46,2.76,.23),STEEL,Kit.METAL)
	m.box(Vector3(x,1.28,.23),Vector3(1.9,2.45,.12),accent,Kit.PAINT)
	m.box(Vector3(x,2.07,.31),Vector3(1.53,.47,.08),Color("334956"),Kit.GLASS)
	m.box(Vector3(x+.73,1.17,.34),Vector3(.07,.51,.08),IVORY,Kit.METAL)
	m.box(Vector3(x,2.74,.57),Vector3(3.22,.18,1.44),STEEL,Kit.METAL)
	m.box(Vector3(x,2.88,.57),Vector3(3.28,.15,1.49),SNOW,Kit.SNOW)
	m.box(Vector3(x,2.61,.59),Vector3(.81,.08,.16),AMBER,Kit.LIGHT)
	for s in [-1.,1.]:
		m.beam(Vector3(x+s*1.35,2.13,.04),Vector3(x+s*1.35,2.66,1.14),.08,.08,STEEL)

func _highrise(m: Kit, canal: bool, open: bool, variant: int):
	var trim := GOLD if canal else (COPPER if variant else IVORY)
	var frame := RED if canal else STEEL
	# Vertical fins, deep spandrels and continuous bronze drip rails.
	for i in 13:
		var x := (i-6)*20./12.
		var depth := .45 if i%3==0 else .17
		m.box(Vector3(x,9.44,depth*.44),Vector3(.145 if i%3==0 else .076,6.3,depth),trim if i%3==0 else frame,Kit.METAL)
	for row in [2,3,4]:
		m.box(Vector3(0,3.15*row,.17),Vector3(20.28,.31,.45),frame,Kit.METAL)
		m.box(Vector3(0,3.15*row+.15,.39),Vector3(20.35,.07,.13),trim,Kit.METAL)
	if open:
		if not canal:
			# Recessed lighting and a folded fascia on the free edges of the
			# covered walk. Keep the full height of the shop signs and doors.
			m.box(Vector3(0,5.34,.19),Vector3(20.73,.67,.7),frame,Kit.METAL)
			m.box(Vector3(0,5.04,.58),Vector3(20.84,.09,.14),trim,Kit.METAL)
			for bay in 6:
				var x := (bay-2.5)*20./6.
				m.box(Vector3(x,4.86,-.17),Vector3(2.95,.09,.44),frame,Kit.METAL)
				m.box(Vector3(x,4.8,-.17),Vector3(2.67,.04,.16),AMBER,Kit.LIGHT)
				for j in 3:
					m.box(Vector3(x+(j-1)*.83,5.37,.59),Vector3(.065,.56,.13),trim,Kit.METAL)
		return
	var lintel := 5.55 if canal else 4.4
	m.box(Vector3(0,lintel-.5,.21),Vector3(20.1,.87,.56),frame,Kit.METAL)
	m.box(Vector3(0,lintel-.96,.39),Vector3(20.15,.1,.79),trim,Kit.METAL)
	for bay in 6:
		var x := (bay-2.5)*20./6.
		m.box(Vector3(x,.34,.095),Vector3(3.34,.69,.21),frame)
		m.box(Vector3(x,lintel*.5-.12,.047),Vector3(3.33,lintel-1.52,.09),Color("213b49"),Kit.GLASS)
		m.box(Vector3(x,lintel-1.23,.13),Vector3(2.78,.08,.14),AMBER,Kit.LIGHT)
		for j in 3:
			var at := x+(j-1)*.91
			var h := .47+posmod(bay+j+variant,3)*.34
			m.box(Vector3(at,.67+h*.5,.145),Vector3(.68,h,.14),trim if j==1 else frame,Kit.METAL)
			m.box(Vector3(at,.7+h,.18),Vector3(.68,.06,.25),IVORY,Kit.PAINT)
			if canal:
				m.box(Vector3(at,2.48,.23),Vector3(.06,3.64,.08),trim,Kit.METAL)
			else:
				m.taper(Vector3(at,.73+h,.21),.43,.19,.115,Color("73ada6") if j==variant else COPPER,Kit.METAL)
		for s in [-1.,1.]:
			m.box(Vector3(x+1.61*s,lintel*.5,.2),Vector3(.125,lintel,.51),trim,Kit.METAL)
		m.box(Vector3(x,lintel-1.62,.21),Vector3(3.25,.079,.14),trim,Kit.METAL)
		m.box(Vector3(x,1.88,.27),Vector3(.072,3.58,.17),frame,Kit.METAL)
