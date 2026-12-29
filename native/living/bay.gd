extends RefCounted
## Projected oriels on blind bays only. The original mapped aperture takes
## over in the distance. Unit scales are metres, outward axis is +Z.
const Kit = preload("res://native/architecture_mesh.gd")
const INK = Color("302930")
const OAK = Color("885639")
const LINEN = Color("dfccb0")
const BRASS = Color("c59a55")
const ACCENTS = ["914139","476261","663735","475672","226251","8c582a","8b432e","4f395a"]
static var stock := {}
static var pane: QuadMesh

static func fit(parent: Node3D, at: Vector3, variant: int, size := Vector3.ONE, yaw := 0.):
	if not stock.has(variant): stock[variant] = _room(variant)
	var bay := Kit.place(parent,stock[variant],"Oriel",39.)
	bay.transform = Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),at)
	if not pane:
		pane = QuadMesh.new()
		pane.size = Vector2(2.32,1.72)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.53,.71,.78,.115)
		glass.roughness = .137
		glass.metallic_specular = .68
		pane.material = glass
	var cover := Kit.place(bay,pane,"FloatGlass",31.)
	cover.position = Vector3(0,.91,.966)
	return bay

static func _room(id: int) -> Mesh:
	var m := Kit.new()
	m.lod_error = .048
	var accent := Color(ACCENTS[id])
	var frame := INK if id<4 else OAK.darkened(.3)
	var light := Color("ffce85") if id%2==0 or id>5 else Color("cad4da")
	m.box(Vector3(0,.91,0),Vector3(2.4,1.82,.066),LINEN.darkened(.43),Kit.STONE)
	for side in [-1.,1.]:
		m.box(Vector3(1.17*side,.91,.496),Vector3(.072,1.82,1.),frame,Kit.ASH)
		m.box(Vector3(1.126*side,.91,.5),Vector3(.016,1.75,.91),accent,Kit.CLOTH)
	for y in [.017,1.797]:
		m.box(Vector3(0,y,.495),Vector3(2.49,.081,1.1),frame,Kit.ASH)
		m.jamb(Vector3(0,y,1.053),Vector3(2.48,.016,.021),BRASS,Kit.METAL)
	m.box(Vector3(0,.064,.51),Vector3(2.26,.017,.91),OAK,Kit.PARQUET)
	m.box(Vector3(0,1.739,.51),Vector3(2.26,.026,.91),LINEN,Kit.STONE)
	m.box(Vector3(0,1.433,.978),Vector3(2.32,.041,.062),frame,Kit.ASH)
	for side in [-1.,1.]:
		m.box(Vector3(side*.689,.91,.98),Vector3(.036,1.72,.063),frame,Kit.ASH)
	# Wall hung frame, two mouldings and a floating bookcase.
	m.jamb(Vector3(-.55,1.08,.07),Vector3(.84,.699,.059),frame,Kit.ASH)
	m.jamb(Vector3(-.55,1.08,.102),Vector3(.776,.639,.012),LINEN,Kit.CLOTH)
	m.jamb(Vector3(-.55,1.08,.111),Vector3(.65,.511,.01),accent,Kit.CLOTH)
	for row in 2:
		var y := .86+.34*row
		m.box(Vector3(.663,y,.179),Vector3(.866,.037,.28),OAK,Kit.ASH)
		m.fine_detail = true
		for j in 7:
			var col: Color = [LINEN,frame,accent,OAK][(j+id+row)%4]
			var h := .153+.023*((j*3+row+id)%6)
			m.box(Vector3(.34+j*.081,y+.02+h*.5,.19),Vector3(.073,h,.195),col,Kit.CLOTH)
			m.jamb(Vector3(.34+j*.081,y+.052,.29),Vector3(.062,.015,.01),BRASS,Kit.METAL)
		m.fine_detail = false
	if id<2:
		m.box(Vector3(-.21,.211,.385),Vector3(1.53,.242,.531),frame,Kit.ASH)
		m.box(Vector3(-.21,.54,.183),Vector3(1.53,.418,.186),accent,Kit.CLOTH,Basis(Vector3.RIGHT,-.13))
		for s in [-1.,1.]:
			m.box(Vector3(-.21+s*.363,.397,.481),Vector3(.718,.13,.356),accent,Kit.CLOTH)
			m.box(Vector3(-.21+s*.553,.555,.386),Vector3(.273,.283,.12),LINEN,Kit.CLOTH,Basis(Vector3.BACK,s*.28))
	else:
		for s in [-1.,1.]:
			m.box(Vector3(s*.77,.361,.498),Vector3(.082,.59,.377),OAK,Kit.ASH)
		m.box(Vector3(0,.668,.486),Vector3(1.92,.067,.546),OAK,Kit.ASH)
		if id<4:
			m.taper(Vector3(-.38,.7,.454),.203,.09,.018,frame,Kit.METAL)
			m.box(Vector3(-.38,1.015,.448),Vector3(.586,.337,.05),INK,Kit.METAL,Basis(Vector3.RIGHT,-.12))
			m.box(Vector3(-.38,.716,.672),Vector3(.418,.019,.143),frame,Kit.METAL)
		else:
			for j in 4:
				var pot := Vector3(-.648+.312*j,.704,.538-.069*(j%2))
				var height := .127+.048*((id+j)%4)
				m.taper(pot,height,.068,.113,accent,Kit.TILE,10)
				m.taper(pot+Vector3.UP*height,.064,.113,.049,BRASS,Kit.METAL,10)
				m.taper(pot+Vector3.UP*(height+.064),.038,.048,.059,LINEN,Kit.TILE,10)
	var pendant := Vector3(.125,1.39,.518)
	m.taper(pendant,.34,.008,.008,INK,Kit.METAL)
	m.taper(pendant,.15,.158,.047,BRASS,Kit.METAL,12)
	m.taper(pendant-Vector3.UP*.043,.053,.079,.099,light,Kit.LIGHT)
	m.fine_detail = true
	if id in [2,3,5]:
		for k in 8+id:
			m.box(Vector3(0,1.71-.037*k,.862),Vector3(2.22,.009,.055),LINEN,Kit.METAL,Basis(Vector3.RIGHT,.67))
	else:
		for s in [-1.,1.]:
			for k in 10:
				var a := Vector3((1.098-k*.031)*s,.107,.829+.04*(k%2))
				var b := Vector3((1.098-(k+1)*.031)*s,.107,.829+.04*((k+1)%2))
				var up := Vector3.UP*1.59
				if s>0: m.face(b,a,a+up,b+up,accent,Kit.CLOTH)
				else: m.face(a,b,b+up,a+up,accent,Kit.CLOTH)
	return m.bake()
