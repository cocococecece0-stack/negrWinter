extends RefCounted
## The northern shop keeps its original 8 x 7 m load-bearing envelope.
## A 5 x 7 m sales bay and a 3 m dispatch aisle share the working counter.
const K=preload("res://native/architecture_mesh.gd")
const IVORY=Color("d9cfb4")
const ENAMEL=Color("426062")
const BRASS=Color("be9460")
const STEEL=Color("b2b8b3")
const DARK=Color("413933")

static func front(room:Node3D,shell:K,tint:Color):
	# Collision remains continuous, including across the transparent section.
	var wall:=StaticBody3D.new()
	var s:=CollisionShape3D.new()
	s.shape=BoxShape3D.new()
	s.shape.size=Vector3(3,6,.25)
	wall.position=Vector3(-2.5,3,3.5)
	wall.add_child(s)
	room.add_child(wall)
	# 1.96 x 1.44 m aperture, high sill behind the espresso bar.
	for x in [-3.74,-1.26]:
		shell.box(Vector3(x,3,3.5),Vector3(.52,6,.25),tint,K.PAINT)
	shell.box(Vector3(-2.5,.51,3.5),Vector3(1.96,1.02,.25),tint,K.PAINT)
	shell.box(Vector3(-2.5,4.23,3.5),Vector3(1.96,3.54,.25),tint,K.PAINT)
	var glass:=QuadMesh.new()
	glass.size=Vector2(1.96,1.44)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("pane.gdshader")
	mat.set_shader_parameter("frost",.87)
	mat.set_shader_parameter("size_m",glass.size)
	glass.material=mat
	var window:=K.place(room,glass,"FrostedStreetWindow",26.)
	window.position=Vector3(-2.5,1.74,3.50)
	var m:=K.new()
	for x in [-3.48,-2.74,-1.52]:
		m.jamb(Vector3(x,1.74,3.47),Vector3(.073,1.55,.24),IVORY,K.ASH)
	for y in [1.02,2.14,2.46]:
		m.box(Vector3(-2.5,y,3.47),Vector3(2.04,.069,.24),IVORY,K.ASH)
	m.box(Vector3(1.0,2.9,0),Vector3(.13,.23,6.76),ENAMEL,K.ASH)
	m.box(Vector3(1.0,2.765,0),Vector3(.15,.025,6.76),BRASS,K.METAL)
	m.box(Vector3(-2.5,.975,3.14),Vector3(2.24,.09,.55),BRASS,K.ASH)
	for x in [-3.33,-1.71]:
		m.beam(Vector3(x,.48,3.36),Vector3(x,.932,2.91),.052,.052,ENAMEL)
	m.pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-3.06,1.02,3.126))
	machine(m)
	K.place(room,m.bake(),"CopperGroupAndMill",17.)
	var bar:=StaticBody3D.new()
	var edge:=CollisionShape3D.new()
	edge.shape=BoxShape3D.new()
	edge.shape.size=Vector3(2.24,1.01,.51)
	bar.position=Vector3(-2.5,.514,3.14)
	bar.add_child(edge)
	room.add_child(bar)

static func machine(m:K):
	m.box(Vector3(0,.043,0),Vector3(.585,.058,.39),ENAMEL,K.METAL)
	m.box(Vector3(0,.213,-.117),Vector3(.557,.328,.133),STEEL,K.METAL)
	m.box(Vector3(0,.347,-.022),Vector3(.586,.15,.325),ENAMEL,K.PAINT)
	for side in [-1.,1.]:
		m.box(Vector3(side*.276,.217,-.061),Vector3(.042,.418,.305),BRASS,K.METAL)
		m.taper(Vector3(side*.117,.221,.073),.058,.048,.064,BRASS,K.METAL,20)
		m.taper(Vector3(side*.117,.203,.073),.024,.013,.015,STEEL,K.METAL)
		m.beam(Vector3(side*.117,.235,.112),Vector3(side*.159,.226,.26),.03,.03,DARK,K.ASH)
		m.beam(Vector3(side*.227,.277,.09),Vector3(side*.258,.115,.154),.012,.012,STEEL)
		for i in 3:
			m.box(Vector3(side*(.107+.041*i),.351,.15),Vector3(.03,.023,.021),IVORY,K.PAINT)
	for i in 21:
		m.box(Vector3(-.223+i*.022,.075,.068),Vector3(.008,.009,.21),STEEL,K.METAL)
	for i in 16:
		var a:=TAU*i/16.
		m.box(Vector3(.049*cos(a),.35+.049*sin(a),.148),Vector3(.012,.02,.014),BRASS,K.METAL,Basis(Vector3.BACK,a))
	m.beam(Vector3(0,.35,.158),Vector3(.021,.379,.158),.005,.005,IVORY)
	m.taper(Vector3(-.424,0,0),.225,.089,.062,ENAMEL,K.PAINT,20)
	m.taper(Vector3(-.424,.225,0),.139,.048,.091,BRASS,K.METAL,24)
	m.taper(Vector3(-.424,.364,0),.012,.094,.095,DARK,K.ASH,24)
