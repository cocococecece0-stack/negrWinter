extends RefCounted
const K = preload("res://native/architecture_mesh.gd")
const IRON := Color("3e4645")
const RIM := Color("787974")
const OAK := Color("ca8451")
const INK := Color("243339")
const BONE := Color("dad3c3")

static func ironwork(m: K, i: int, district: int):
	# A few paper folds and leaf fragments trapped at the upstream grate.
	for j in 7:
		var t := float((j*13+i*7+district*3)%17)
		var at := Vector3(6.84-.016*t,-.066,14.25+t*.061)
		var a := Vector3(sin(t),0,cos(t))*(.027+.005*j)
		var b := Vector3.UP.cross(a)*.68
		var lift := Vector3.UP*(.011+.009*cos(t))
		var dye: Color = [Color("766242"),Color("a99063"),Color("ccc3af")][j%3]
		m.face(at-a-b,at+a-b,at+a+lift,at-a+lift,dye,K.PAINT)
		m.face(at-a+lift,at+a+lift,at+a+b,at-a+b,dye,K.PAINT)

static func soffit(m: K, width: float, back: float, area: int):
	var dark: Color = [OAK,Color("ac5d44"),Color("8d9668"),Color("707d83")][area]
	var timber := K.ASH if area!=3 else K.METAL
	var span := 2.*back-3.02
	for s in [-1.,1.]:
		var rail := Vector3(s*(width-.56),4.19,1.12)
		m.box(rail,Vector3(.34,.13,span),INK,K.METAL)
		for j in 7:
			var x: float = s*(width-.53-j*.174)
			var section := Vector3(x,4.345+.068*sin(j*.84+area),1.1)
			m.box(section,Vector3(.085,.197,span),dark,timber)
		for k in 6:
			var p := rail+Vector3(0,-.14,(k-2.5)*span/6.)
			m.beam(p,p+Vector3(-s*1.29,0,0),.063,.063,IRON)
			m.beam(p+Vector3(-s*1.23,0,0),p+Vector3(-s*1.23,.526,0),.025,.025,RIM)
		m.fine_detail = true
		for j in 19:
			var x: float = s*(width-1.12-.133*j)
			var z := back-.19
			m.jamb(Vector3(x,2.56,z-.071),Vector3(.067,3.81,.138),dark,timber)
		m.fine_detail = false
	for k in 4:
		var p := Vector3(0.,4.44,1.1+span*(k-1.5)*.23)
		m.box(p,Vector3(2.97,.084,.69),IRON,K.METAL)
		for j in 7:
			m.box(p+Vector3(0,-.058,.08*(j-3)),Vector3(2.78,.064,.028),BONE,K.METAL,Basis(Vector3.RIGHT,.54))
