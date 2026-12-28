extends RefCounted
const Kit = preload("res://native/architecture_mesh.gd")
var parts := {}
var mat := ShaderMaterial.new()
var shells := {}

func setup(mobile: bool):
	mat.shader = preload("res://native/aurelia_art/roof.gdshader")
	preload("res://native/aurelia_art/district.gd").scan(mat,"timber","streets/dark_wood")
	mat.set_shader_parameter("intake",load("res://assets/aurelia_art/intake.png"))
	for profile in [("mobile" if mobile else "pc"),"mobile_far"]:
		var scene: Node = load("res://assets/aurelia_art/roof_"+profile+".glb").instantiate()
		for label in ["Cistern","Chiller"]:
			var node := scene.find_child(label,true,false) as MeshInstance3D
			var mesh: ArrayMesh = node.mesh.duplicate()
			mesh.surface_set_material(0,mat)
			parts[label+("_low" if profile=="mobile_far" else "")] = mesh
		scene.free()

func add_to(body: Node3D, at: Vector3, variant: int, orientation: int) -> Node3D:
	var label := "Cistern" if variant%2==1 else "Chiller"
	var root := Node3D.new()
	root.name = "Mechanical"
	body.add_child(root)
	root.position = at
	root.rotation.y = orientation*PI*.5
	Kit.place(root,parts[label],"Service",0.)
	root.set_meta("type",variant%2)
	root.set_meta("height",4.92 if variant%2 else 1.16)
	if not shells.has(variant): shells[variant] = service(variant)
	Kit.place(root,shells[variant],"Landing",131.)
	root.set_meta("extent",Vector3(3.19,9.9 if variant%2 else 4.,3.44))
	return root

static func service(variant: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .163
	if variant%2==0:
		# Stair head with a folded drip edge behind the cooling unit.
		var origin := Vector3(0.,1.303,-2.62)
		m.box(origin,Vector3(4.54,2.6,1.59),Color("5c6668"))
		m.box(origin+Vector3.UP*1.34,Vector3(4.72,.135,1.78),Color("32383e"),Kit.METAL)
		m.jamb(Vector3(-1.1,1.14,-1.77),Vector3(1.16,2.28,.15),Color("353c41"),Kit.METAL)
		for y in [.45,.65,.85,1.05,1.25,1.45,1.65]:
			m.jamb(Vector3(.984,y,-1.79),Vector3(1.83,.109,.17),Color("818481"),Kit.METAL)
		m.taper(Vector3(.98,2.65,-2.37),.842,.28,.28,Color("7d7465"),Kit.METAL)
		m.taper(Vector3(.98,3.48,-2.37),.166,.36,.17,Color("434548"),Kit.METAL)
	else:
		for x in [-1.,1.]:
			m.beam(Vector3(2.37,0,x*1.6),Vector3(2.37,.83,x*1.6),.071,.071,Color("878781"))
		for y in [.42,.817]:
			m.beam(Vector3(2.37,y,-1.6),Vector3(2.37,y,1.6),.063,.063,Color("878781"))
	m.fine_detail = true
	if variant==2:
		# Service hatch and folded exhaust on the stair head.
		m.box(Vector3(-.817,2.784,-2.58),Vector3(1.32,.17,.94),Color("304247"),Kit.METAL)
		for j in 5:
			m.box(Vector3(-.817,2.889,-2.93+j*.173),Vector3(1.28,.036,.065),Color("94977e"),Kit.METAL)
	elif variant==3:
		for s in [-1.,1.]:
			m.beam(Vector3(2.45,0,s*.289),Vector3(2.45,4.9,s*.289),.054,.049,Color("9b9081"))
			for h in [1.,3.5]:
				m.beam(Vector3(1.83,h,s*.289),Vector3(2.45,h,s*.289),.043,.043,Color("82715c"))
		for j in 15:
			m.beam(Vector3(2.45,j*.3+.28,-.29),Vector3(2.45,j*.3+.28,.29),.04,.04,Color("9b9081"))
	return m.bake()

static func skyline(tank: bool) -> ArrayMesh:
	var m := Kit.new()
	var iron := Color("454849")
	if tank:
		for i in [-1.,1.]:
			for j in [-1.,1.]:
				m.taper(Vector3(i*1.54,0,j*1.54),2.81,.207,.179,iron,Kit.METAL,4)
		m.taper(Vector3.UP*2.69,4.19,2.03,1.92,Color("734f3a"),Kit.PAINT,9)
		m.taper(Vector3.UP*6.88,1.15,2.12,.05,iron,Kit.METAL,9)
	else:
		m.box(Vector3.UP*1.01,Vector3(4.72,2.02,2.94),Color("81888a"),Kit.METAL)
		m.box(Vector3(0,1.4,-2.4),Vector3(4.32,2.8,1.61),iron,Kit.METAL)
	return m.bake()
