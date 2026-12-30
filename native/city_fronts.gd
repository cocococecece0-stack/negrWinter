extends RefCounted
## One reusable mesh per street corner style. Two elevations share a draw.
## Base meshes, active interiors, colliders and the skyline survive the LOD.
const Kit = preload("res://native/architecture_mesh.gd")
const Yard = preload("res://native/morozov_facades/yard.gd")
const WinterFront = preload("res://native/morozov_facades/front.gd")
const Parts = preload("res://native/morozov_facades/parts.gd")
const North = preload("res://native/north/street.gd")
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
var roofs := {}
var winter := preload("res://native/morozov_rooflines.gd").new()

func decorate(body: Node3D, blocks: Array, district: int):
	if district<8: winter.build(body,blocks,district)
	for block in blocks:
		var p: Vector3 = block[0]
		var size: Vector3 = block[1]
		var base := p.y-size.y*.5
		if base>6.1 or size.x<15.: continue # rooftop setbacks
		# Keep the existing arcade, galleries, ports and their doorways clear.
		var open := base>1.
		var family := 3 if district==9 else 2 if district==8 else 0
		var rows := mini(4,roundi((p.y+size.y*.5+.09)/3.15))
		var variant := posmod(roundi(body.position.x*.01+body.position.z*.03)+int(p.x>0.)+2*int(p.z<0.),4)
		# Distinguish the high-rise corner in the cache even on the
		# walking seam between Telecentre and the residential streets.
		var tower := district==5 and winter.mobile
		var omit := North.side(body,p) if district==0 else -1
		if omit>=0: North.new().build(body,p,size,winter.mobile)
		var key := Vector4i(10+district if district<8 else family,rows,int(open),variant+4*(omit+1))
		if not cache.has(key):
			var m := Kit.new()
			m.lod_error = .069 if tower else .105
			for face in 2:
				if face==omit: continue
				var basis := Basis(Vector3.UP,face*PI*.5)
				m.pose = Transform3D(basis,basis.z*10.)
				if district<8: WinterFront.build(m,self,rows,district,variant,face)
				else: _highrise(m,family==3,open,(variant+face)%4)
			cache[key] = winter.library.assembled(m) if district<8 else m.bake()
		var node := Kit.place(body,cache[key],"StreetCorner",76. if district<8 else 83.)
		var orient := (0 if p.x<0. else 3) if p.z<0. else (1 if p.x<0. else 2)
		# Scale in parent axes after rotating, so a rectangular footprint fits
		# exactly even if the short elevation faces the other street.
		node.transform = Transform3D(Basis.from_scale(Vector3(size.x*.05,1.,size.z*.05))*Basis(Vector3.UP,orient*PI*.5),Vector3(p.x,-.09,p.z))
		if district<8 and not open and omit!=0 and variant%2==0:
			var style := (4 if district in [1,2,3,6,7] else 2 if district in [4,5] else 0)+int(variant==2)
			preload("res://native/living/bay.gd").fit(node,Vector3(-5.,.783,10.375),style,Vector3(1.,.968,.78))
		if district==1 and variant!=3:
			if not roofs.has(variant): roofs[variant] = _gable(variant)
			var roof := Kit.place(body,roofs[variant],"SnowRoof",155.)
			roof.set_meta("station_gable",true)
			roof.transform = node.transform.translated(Vector3.UP*(size.y+.25))

func _gable(variant: int) -> ArrayMesh:
	# Vary the pitch and masonry, keeping the original roof plant inside.
	var m := Kit.new()
	m.lod_error = .14
	var ridge := 3.1+variant*.6
	var wall := Color("835946") if variant!=1 else Color("756458")
	for sign_x in [-1.,1.]:
		var a := Vector3(sign_x*10.68,0,-10.62)
		var b := Vector3(sign_x*.32,ridge,-10.62)
		var span := Vector3.BACK*21.24
		if sign_x<0.: m.face(a,a+span,b+span,b,SNOW,Kit.SNOW)
		else: m.face(a,b,b+span,a+span,SNOW,Kit.SNOW)
		m.box(Vector3(sign_x*10.46,-.08,0),Vector3(.4,.24,21.24),STEEL,Kit.METAL)
		# Exposed apron beneath the existing cap. Keep the ridge and slopes.
		var slope: float = sign_x*atan(ridge/10.36)
		m.box(Vector3(sign_x*10.59,-.081,0),Vector3(.71,.115,21.32),wall,Parts.ROOF_TILE,Basis(Vector3.BACK,-slope))
	m.box(Vector3(0,ridge,0),Vector3(.72,.21,21.4),SNOW,Kit.SNOW)
	for side in [-1.,1.]:
		m.pose = Transform3D(Basis(Vector3.UP,0. if side>0 else PI),Vector3(0,0,side*10.15))
		m.face(Vector3(-10.4,-.07,0),Vector3(10.4,-.07,0),Vector3(.36,ridge,0),Vector3(-.36,ridge,0),wall,Kit.PAINT)
		for s in [-1.,1.]:
			m.beam(Vector3(s*10.65,0,.42),Vector3(s*.27,ridge,.42),.25,.36,IVORY,Kit.STONE)
		m.box(Vector3(0,1.4,.12),Vector3(1.66,.96,.28),IVORY)
		m.box(Vector3(0,1.4,.28),Vector3(1.4,.78,.08),STEEL,Kit.GLASS)
		m.fine_detail = true
		for i in 4:
			m.box(Vector3(0,1.13+.18*i,.36),Vector3(1.35,.045,.13),STEEL,Kit.METAL)
		m.fine_detail = false
		m.box(Vector3(3.7,2.,-4.6),Vector3(.98,4.3,1.12),wall)
		m.box(Vector3(3.7,4.21,-4.6),Vector3(1.19,.19,1.32),SNOW,Kit.SNOW)
	preload("res://native/urban_art/roofscape.gd").winter(m,1,true,ridge)
	Parts.tag(m,0,Parts.ROOF)
	return winter.library.assembled(m)

func _stoop(m: Kit, accent: Color, x: float, district: int, face: int):
	m.fine_detail = true
	if district in [2,3,6,7]:
		Yard.loading(m,x,district,face==1)
		m.fine_detail = false
		return
	if face==0:
		Yard.cast_seat(m,winter.library.parts,x)
	else:
		for s in [-1.,1.]:
			m.box(Vector3(x+.94*s,.17,.55),Vector3(.09,.52,.61),STEEL,Kit.METAL)
			m.beam(Vector3(x+.94*s,.31,.29),Vector3(x+.94*s,1.01,.15),.085,.075,STEEL)
		for i in 3:
			m.box(Vector3(x,.43,.39+.17*i),Vector3(2.6,.065,.15),accent,Kit.PAINT)
			m.box(Vector3(x,.66+.13*i,.31-.024*i),Vector3(2.6,.105,.065),accent,Kit.PAINT)
		m.box(Vector3(x,.99,.26),Vector3(2.62,.047,.09),SNOW,Kit.SNOW)
		m.box(Vector3(x-.68,.49,.52),Vector3(1.2,.074,.58),SNOW,Kit.SNOW)
	var bin := Vector3(x+1.95,-.08,.52)
	if face==0: Yard.litter(m,bin+Vector3.UP*.08)
	m.taper(bin,.85,.23,.31,STEEL,Kit.PAINT)
	m.taper(bin+Vector3.UP*.78,.07,.326,.326,IVORY,Kit.METAL)
	for sign_x in [-1.,1.]:
		m.box(bin+Vector3(sign_x*.32,.58,0),Vector3(.052,.96,.07),STEEL,Kit.METAL)
	m.box(bin+Vector3.UP*1.05,Vector3(.73,.06,.59),SNOW,Kit.SNOW)
	m.fine_detail = false

func _shop(m: Kit, accent: Color, variant: int):
	m.box(Vector3(0,2.86,.31),Vector3(6.92,.64,.58),accent,Kit.PAINT)
	m.box(Vector3(0,3.21,.34),Vector3(7.12,.13,.72),SNOW,Kit.SNOW)
	m.lettering("ПЕКАРНЯ" if variant==0 else "АТЕЛЬЕ",Vector3(0,2.85,.62),5.,.46,AMBER)
	# The awning rolls over its nose and returns above the shop glazing.
	# Each fabric gore shares a seam with the next. The full roll survives LOD.
	var seam := [Vector2(.22,2.584),Vector2(.77,2.563),Vector2(1.22,2.421),Vector2(1.466,2.245),Vector2(1.547,2.143),Vector2(1.551,2.012)]
	for i in 13:
		var paint := accent if i%2==0 else IVORY.darkened(.21)
		var left := (i-6.5)*.51
		var w := Vector3.RIGHT*.51
		for k in seam.size()-1:
			var a := Vector3(left,seam[k].y,seam[k].x)
			var b := Vector3(left,seam[k+1].y,seam[k+1].x)
			m.face(a,b,b+w,a+w,paint,Kit.CLOTH)
			m.face(a+w,b+w,b,a,paint.darkened(.32),Kit.CLOTH)
			# Taut canvas over the rolled nose, loose at the bottom.
			const GIVE := [0.,.14,.21,.092,.08,.68]
			for j in 8:
				var edge := k+int(j%4 in [1,2])
				m.finishes[m.finishes.size()-8+j].y = -GIVE[edge]
	# One large window behind the iron glazing bars and a smaller door light.
	for x in [1.66,-1.666]:
		var glass := m.finishes.size()
		var door: bool = x<0.
		var bottom := .648 if not door else 1.1
		var width := .744 if door else 1.126
		var q := Vector3(x-width,bottom,.334)
		var span := Vector3.RIGHT*2.*width
		var rise := Vector3.UP*(2.134-bottom)
		m.face(q,q+span,q+span+rise,q+rise,TEAL,26)
		for k in 4:
			m.finishes[glass+k] = Vector2(26.+(.875 if k in [1,2] else .125),16.*(10+variant+int(door))+int(k>1))
		for sign_x in [-1.,1.]:
			m.jamb(Vector3(x+sign_x*width*.5,bottom+rise.y*.5,.355),Vector3(.051,rise.y,.069),STEEL,Kit.METAL)
		m.jamb(Vector3(x,1.831,.36),Vector3(width*2.,.057,.08),COPPER,Kit.METAL)
	m.fine_detail = true
	for side in [-1.,1.]:
		m.taper(Vector3(-1.045+.051*side,.863,.381),.533,.023,.023,COPPER,Kit.METAL,6)
	# A cut brass light trough, a narrow display return and timber trays.
	m.box(Vector3(1.66,2.042,.415),Vector3(2.21,.093,.26),STEEL,Kit.METAL)
	m.box(Vector3(1.66,1.988,.46),Vector3(2.08,.024,.119),AMBER,Kit.LIGHT)
	for rack in 2:
		var shelf := .713+rack*.366
		m.box(Vector3(1.66,shelf,.452),Vector3(2.29,.061,.283),COPPER,Kit.ASH)
		for item in 4:
			var x := .875+.519*item
			if variant==0:
				m.taper(Vector3(x,shelf+.025,.464),.119,.189,.121,Color("c07838"),Kit.ASH,7)
				m.taper(Vector3(x,shelf+.144,.464),.036,.121,.004,Color("db9c52"),Kit.ASH,7)
			else:
				m.box(Vector3(x,shelf+.126,.457),Vector3(.382,.185,.19),accent if item%2 else IVORY,Kit.CLOTH)
	m.fine_detail = false

func _door(m: Kit, x: float, accent: Color, shop: bool):
	m.box(Vector3(x,1.38,.09),Vector3(2.46,2.76,.23),STEEL,Kit.METAL)
	m.box(Vector3(x,1.28,.23),Vector3(1.9,2.45,.12),accent,Kit.PAINT)
	m.box(Vector3(x,2.07,.31),Vector3(1.53,.47,.08),Color("334956"),Kit.GLASS)
	m.box(Vector3(x+.73,1.17,.34),Vector3(.07,.51,.08),IVORY,Kit.METAL)
	if shop: return
	m.box(Vector3(x,2.74,.57),Vector3(3.22,.18,1.44),STEEL,Kit.METAL)
	m.box(Vector3(x,2.88,.57),Vector3(3.28,.15,1.49),SNOW,Kit.SNOW)
	m.box(Vector3(x,2.61,.59),Vector3(.81,.08,.16),AMBER,Kit.LIGHT)
	for s in [-1.,1.]:
		m.beam(Vector3(x+s*1.35,2.13,.04),Vector3(x+s*1.35,2.66,1.14),.08,.08,STEEL)

func _highrise(m: Kit, canal: bool, open: bool, variant: int):
	var trim := GOLD if canal else (COPPER if variant%2 else IVORY)
	var frame: Color = RED if canal else [Color("275456"),Color("733a32"),Color("244961"),STEEL][variant]
	# Vertical fins, deep spandrels and continuous bronze drip rails.
	for i in 13:
		var x := (i-6)*20./12.
		var major := i%(3 if canal or variant%2 else 4)==0
		var depth := (.45 if canal else .54+.11*variant) if major else .17
		m.fine_detail = not major
		m.jamb(Vector3(x,9.44,depth*.44),Vector3(.145 if major else .076,6.3,depth),trim if major else frame,Kit.METAL)
		m.fine_detail = false
	for row in [2,3,4]:
		m.box(Vector3(0,3.15*row,.17),Vector3(20.28,.31,.45),frame,Kit.METAL)
		m.box(Vector3(0,3.15*row+.15,.39),Vector3(20.35,.07,.13),trim,Kit.METAL)
	if open:
		if not canal:
			# Recessed lighting and a folded fascia on the free edges of the
			# covered walk. Keep the full height of the shop signs and doors.
			m.box(Vector3(0,5.34,.19),Vector3(20.73,.67,.7),frame,Kit.METAL)
			m.box(Vector3(0,5.04,.58),Vector3(20.84,.09,.14),trim,Kit.METAL)
			# Building numbers above the arcade, clear of venue signage below.
			m.box(Vector3(0,5.41,.59),Vector3(2.18,.87,.25),frame,Kit.PAINT)
			m.lettering(["118","206","324","410"][variant],Vector3(0,5.41,.732),1.86,.61,AMBER)
			for bay in 6:
				var x := (bay-2.5)*20./6.
				m.box(Vector3(x,4.86,-.17),Vector3(2.95,.09,.44),frame,Kit.METAL)
				m.box(Vector3(x,4.8,-.17),Vector3(2.67,.04,.16),AMBER,Kit.LIGHT)
				if bay in [0,5]:
					for j in 3:
						m.jamb(Vector3(x+(j-1)*.83,5.37,.59),Vector3(.065,.56,.13),trim,Kit.METAL)
				if variant%2==0:
					m.box(Vector3(x,5.99,.32),Vector3(2.84,.093,.85),trim,Kit.METAL)
		return
	var lintel := 5.55 if canal else 4.4
	m.box(Vector3(0,lintel-.5,.21),Vector3(20.1,.87,.56),frame,Kit.METAL)
	m.box(Vector3(0,lintel-.96,.39),Vector3(20.15,.1,.79),trim,Kit.METAL)
	if not canal: _marquee(m,variant,frame,trim)
	for bay in 6:
		var x := (bay-2.5)*20./6.
		m.box(Vector3(x,.34,.095),Vector3(3.34,.69,.21),frame)
		var pane := Color("213b49") if canal else Color("345266") if (bay+variant)%3 else Color("714333")
		m.box(Vector3(x,lintel*.5-.12,.061),Vector3(3.33,lintel-1.52,.09),pane,Kit.GLASS)
		m.box(Vector3(x,lintel-1.23,.13),Vector3(2.78,.08,.14),AMBER,Kit.LIGHT)
		m.fine_detail = true
		for j in 3:
			var at := x+(j-1)*.91
			var h := .47+posmod(bay+j+variant,3)*.34
			m.jamb(Vector3(at,.67+h*.5,.145),Vector3(.68,h,.14),trim if j==1 else frame,Kit.METAL)
			m.box(Vector3(at,.7+h,.18),Vector3(.68,.06,.25),IVORY,Kit.PAINT)
			if canal:
				m.jamb(Vector3(at,2.48,.23),Vector3(.06,3.64,.08),trim,Kit.METAL)
			elif variant%2==0:
				# Pendant lamps in the fitting showroom.
				m.box(Vector3(at,2.71,.21),Vector3(.026,.91,.035),trim,Kit.METAL)
				m.taper(Vector3(at,2.14,.21),.26,.31,.12,COPPER,Kit.METAL,6)
				m.box(Vector3(at,2.13,.21),Vector3(.33,.052,.25),AMBER,Kit.LIGHT)
			else:
				# Narrow-necked ceramic vessels on stepped display plinths.
				m.taper(Vector3(at,.73+h,.23),.31,.12,.21,Color("73ada6") if j==1 else COPPER,Kit.PAINT,6)
				m.taper(Vector3(at,1.04+h,.23),.17,.21,.076,Color("73ada6") if j==1 else COPPER,Kit.PAINT,6)
		m.fine_detail = false
		for s in [-1.,1.]:
			m.jamb(Vector3(x+1.61*s,lintel*.5,.2),Vector3(.125,lintel,.51),trim,Kit.METAL)
		m.box(Vector3(x,lintel-1.62,.21),Vector3(3.25,.079,.14),trim,Kit.METAL)
		m.jamb(Vector3(x,1.88,.27),Vector3(.072,3.58,.17),frame,Kit.METAL)

func _marquee(m: Kit, variant: int, frame: Color, trim: Color):
	var light: Color = [Color("7bdbc5"),AMBER,Color("a7d6fa"),Color("ff9d79")][variant]
	m.box(Vector3(0,3.92,.67),Vector3(8.25,.87,.49),frame,Kit.PAINT)
	m.lettering(["LUMEN","EMBER","ORBIT","KILN"][variant],Vector3(0,3.92,.94),6.9,.68,light)
	m.box(Vector3(0,3.45,.75),Vector3(8.5,.1,1.58),trim,Kit.METAL)
	m.box(Vector3(0,3.38,1.48),Vector3(8.37,.056,.073),light,Kit.LIGHT)
	for side in [-1.,1.]:
		for j in 3:
			m.box(Vector3(side*6.97,3.75+.19*j,.56),Vector3(4.4-.84*j,.056,.16),trim,Kit.METAL)
		m.box(Vector3(side*3.68,3.91,.96),Vector3(.35,.35,.07),light,Kit.LIGHT,Basis(Vector3.BACK,PI*.25))
	# A projecting two-sided sign can be seen looking along the pavement.
	var old := m.pose
	var anchor := Vector3(7.84,3.23,1.88)
	m.beam(Vector3(7.84,4.2,.39),Vector3(7.84,4.2,2.51),.11,.11,trim)
	m.box(anchor,Vector3(.22,1.87,1.26),frame,Kit.PAINT)
	for side in [-1.,1.]:
		m.pose = old*Transform3D(Basis(Vector3.UP,side*PI*.5),anchor+Vector3.RIGHT*side*.133)
		m.box(Vector3(0,-.73,0),Vector3(1.,.06,.043),light,Kit.LIGHT)
		m.lettering(["L","E","O","K"][variant],Vector3(0,.06,.014),.91,1.12,light)
	m.pose = old
