extends RefCounted
const K = preload("res://native/architecture_mesh.gd")
const IRON := Color("3e4645")
const RIM := Color("787974")
const OAK := Color("ca8451")
const INK := Color("243339")
const BONE := Color("dad3c3")

static func crossing(m: K):
	var p := Vector3(3.35,3.86,11.596)
	# Bolt the hoods to a folded backplate, clear of the moving lens faces.
	m.jamb(Vector3(3.35,4.24,11.573),Vector3(.497,1.23,.047),INK,K.METAL)
	for x in [-.239,.239]:
		m.jamb(Vector3(3.35+x,4.24,11.59),Vector3(.025,1.24,.061),IRON,K.METAL)
	for k in 3:
		var lens := p+Vector3.UP*k*.38
		for j in 9:
			var a := (float(j)/9.-.5)*3.83
			var u := Vector3(sin(a),cos(a),0)*.172
			var v := Vector3(sin(a+.426),cos(a+.426),0)*.172
			var x := lens+u
			var y := lens+v
			var far_x := x+Vector3.BACK*(.168+u.y*.61)
			var far_y := y+Vector3.BACK*(.168+v.y*.61)
			m.face(x,y,far_y,far_x,INK,K.METAL)
			m.face(y,x,far_x,far_y,IRON,K.METAL)
	var last := Vector3(3.47,4.88,11.34)
	for k in range(1,10):
		var t := k/9.
		var next := Vector3(3.47+4.05*t,4.88-.38*sin(t*PI),11.34)
		m.beam(last,next,.028,.027,INK)
		last = next
	m.beam(Vector3(5.75,4.85,11.4),Vector3(7.52,4.13,11.4),.076,.072,RIM)
	for h in [1.21,3.97,4.23]:
		m.taper(Vector3(7.52,h,11.4),.073,.14,.14,RIM,K.METAL)

static func ironwork(m: K, i: int, district: int):
	var p := Vector3(2.64,-.065,22.57+4.73*((i+district)%4))
	for j in 20:
		var angle := TAU*j/20.
		var u := Vector3(cos(angle),0,sin(angle))
		var v := Vector3(cos(angle+TAU/20.),0,sin(angle+TAU/20.))
		# Two fan triangles per sector pair, no repeated centre vertex.
		if j%2==0:
			var w := Vector3(cos(angle+TAU/10.),0,sin(angle+TAU/10.))
			m.face(p,p+w*.318,p+v*.318,p+u*.318,IRON,K.METAL)
		for k in [1,2]:
			var r1: float = [.0,.318,.343][k]
			var r2: float = [.318,.343,.395][k]
			m.face(p+v*r1,p+v*r2,p+u*r2,p+u*r1,[IRON,INK,RIM][k],K.METAL)
	for k in range(-4,5):
		var reach := sqrt(.092-k*k*.0036)
		m.strip(p+Vector3(-reach,.003,k*.06),p+Vector3(reach,.003,k*.06),.018,Vector3.UP,RIM)
	for s in [-1.,1.]:
		m.box(p+Vector3(s*.237,.007,0),Vector3(.053,.006,.036),INK,K.METAL)
	# A few paper folds and leaf fragments trapped at the upstream grate.
	for j in 7:
		var t := float((j*13+i*7+district*3)%17)
		var at := Vector3(6.84-.016*t,-.066,14.25+t*.061)
		var a := Vector3(sin(t),0,cos(t))*(.027+.005*j)
		var b := a.cross(Vector3.UP)*.68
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
