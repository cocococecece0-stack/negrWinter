extends RefCounted
const Stock = preload("res://native/streetside/stock.gd")
const Kit = preload("res://native/architecture_mesh.gd")
const IRON = Color("47515b")
const SEAL = Color("25292e")
const ZINC = Color("9aa5a8")
const SNOW = Color("dce6e8")
const RUST = Color("874c35")
const OCHRE = Color("d49b46")

static func station(body: Node3D, origin: Vector3, district: int):
	var side := signf(origin.x)
	var industrial := district in [2,3,6,7]
	var unit := Stock.zone(body,"StopServices",Stock.at(origin+Vector3(side*1.68,-.09,3.08)))
	var width := 1.06 if industrial else .67
	Stock.put(unit,"winter","Switch" if industrial else "Fuse",[Stock.at(Vector3(0,.115,.243))])
	var m := Kit.new()
	m.lod_error = .056
	m.box(Vector3(0,.058,.24),Vector3(width,.116,.49),Color("736956"))
	m.box(Vector3(0,1.27,.235),Vector3(width,.055,.5),IRON,Kit.METAL)
	m.box(Vector3(-.029*side,1.32,.284),Vector3(width-.062,.057,.38),SNOW,Kit.SNOW)
	var pipe := .75*side
	m.taper(Vector3(pipe,.24,.109),2.69,.066,.066,ZINC,Kit.METAL,12)
	m.taper(Vector3(pipe,2.93,.109),.18,.07,.126,IRON,Kit.METAL)
	m.beam(Vector3(pipe,.27,.109),Vector3(pipe,.103,.34),.123,.122,ZINC)
	m.fine_detail = true
	for h in [.4,1.65,2.85]:
		m.box(Vector3(pipe,h,.05),Vector3(.19,.055,.129),IRON,Kit.METAL)
		m.taper(Vector3(pipe,h-.026,.109),.052,.075,.075,SEAL,Kit.METAL,12)
	# Two separate conduit bends lead into the back flange below the snow line.
	for i in 2:
		var a := Vector3(-side*(.5+i*.066),3.15,.05)
		var b := Vector3(a.x,1.74-i*.13,a.z)
		var c := Vector3(-side*.195,b.y-.125,b.z)
		m.beam(a,b,.027,.027,SEAL)
		m.beam(b,c,.027,.027,SEAL)
		m.beam(c,Vector3(c.x,1.249,.117),.027,.027,SEAL)
	for h in [2.05,2.78]:
		m.box(Vector3(-.535*side,h,.036),Vector3(.172,.033,.086),ZINC,Kit.METAL)
	m.box(Vector3(-side*.53,1.258,.036),Vector3(.325,.162,.061),IRON,Kit.PAINT)
	m.lettering("М"+str(10+district),Vector3(-side*.53,1.258,.069),.27,.097,OCHRE,Kit.PAINT)
	Kit.place(unit,m.bake(),"RainLeader",31.)
	if not industrial:
		var bin := Vector3(side*9.24,-.09,origin.z-4.19)-unit.position
		var bags := [Stock.at(bin+Vector3(.54*side,0,-.21),.69+district,.93)]
		if district in [0,1]:
			bags.append(Stock.at(bin+Vector3(.2*side,0,-.68),-1.21,.74))
		Stock.put(unit,"winter","Sack",bags,23.)

# Service door on the return wall away from the street elevation and the story entrance.
static func court(body: Node3D, base: Vector3, depth: float, id: int):
	var unit := Stock.zone(body,"ServiceCourt",Stock.at(base+Vector3(0,-.09,depth*.5)))
	var m := Kit.new()
	m.lod_error = .072
	var leaf := Kit.new()
	leaf.lod_error = m.lod_error
	var works := id in [2,6,7]
	var enamel := Color(["345350","734d39","75513a","465c67","486478","425560","805337","5b635b"][id])
	var w := 2.48 if works else 1.34
	var h := 2.72 if works else 2.16
	m.box(Vector3(0,h*.5,.063),Vector3(w+.26,h+.2,.19),SEAL,Kit.METAL)
	m.box(Vector3(0,.047,.269),Vector3(w+.36,.094,.59),ZINC)
	for s in [-1.,1.]:
		var panel := leaf if s<0. else m
		panel.box(Vector3(s*w*.25,h*.5+.05,.163),Vector3(.5*w-.017,h-.095,.081),enamel,Kit.PAINT)
		panel.box(Vector3(s*w*.25,.245,.21),Vector3(.5*w-.025,.29,.018),IRON,Kit.METAL)
		m.box(Vector3(s*(.5*w+1.68),.18,.036),Vector3(3.07,.36,.083),Color("695f52"),Kit.OXIDE)
		m.beam(Vector3(s*w*.51,h-.22,.135),Vector3(s*w*.51,h+.205,1.035),.052,.052,IRON)
	m.box(Vector3(0,h+.222,.596),Vector3(w+.66,.089,1.21),IRON,Kit.METAL)
	m.box(Vector3(.03,h+.33,.63),Vector3(w+.69,.14,1.26),SNOW,Kit.SNOW)
	# Low guard around the service run with anchors, kick bar and a rusted return.
	for i in 4:
		var x := w*.5+.45+i*.88
		m.taper(Vector3(x,0,.59),.78,.032,.032,IRON,Kit.METAL)
		m.box(Vector3(x,.036,.59),Vector3(.145,.072,.145),RUST,Kit.OXIDE)
	for y in [.28,.765]:
		m.box(Vector3(.5*w+1.77,y,.59),Vector3(2.71,.051,.061),OCHRE if works else enamel,Kit.PAINT)
	m.fine_detail = true
	for s in [-1.,1.]:
		for y in [.32,h-.19]:
			m.taper(Vector3(s*.5*w,y,.215),.134,.029,.029,ZINC,Kit.METAL)
		var panel := leaf if s<0. else m
		panel.fine_detail = true
		panel.box(Vector3(.13*s,1.15,.249),Vector3(.031,.229,.098),ZINC,Kit.METAL)
		for j in 6:
			panel.box(Vector3(s*w*.25,h-.28-.051*j,.222),Vector3(w*.34,.025,.056),IRON,Kit.METAL,Basis(Vector3.RIGHT,.32))
	for i in 9:
		var x := w*.5+.27+.334*i
		var length := .09+.24*absf(sin(7.4*i+id))
		m.strip(Vector3(x,.36,.08),Vector3(x+.024,.36-length,.081),.027+.012*(i%3),Vector3.BACK,RUST,Kit.OXIDE)
	leaf.lettering(("ЦЕХ " if works else "М ")+str(id+1),Vector3(-w*.25,1.53,.207),w*.34,.126,ZINC,Kit.PAINT)
	Kit.place(unit,m.bake(),"Hatch",37.)
	var shutter := Kit.place(unit,leaf.bake(),"ServiceLeaf",37.)
	preload("res://native/environment/props.gd").bind(shutter,"ServiceLeaf",[shutter.transform])
	if works:
		var p := Vector3(-w*.5-.69,0,.47)
		Stock.put(unit,"winter","Mix",[Stock.at(p,.14),Stock.at(p+Vector3.LEFT*.52,-.12),
			Stock.at(p+Vector3(-.266,.166,0),PI*.49)],24.)
	else:
		Stock.put(unit,"winter","Sack",[Stock.at(Vector3(-1.42,0,.36),.85*id,.84)],22.)

static func dock(body: Node3D, base: Vector3):
	var unit := Stock.zone(body,"CargoLocks",Stock.at(base+Vector3(0,-.05,6)))
	var m := Kit.new()
	m.lod_error = .094
	for i in 4:
		var x := i*4.-6.
		m.fine_detail = false
		m.box(Vector3(x,3.046,-.37),Vector3(3.03,.112,.84),SNOW,Kit.SNOW)
		for dx in [-1.39,0.,1.39]:
			m.box(Vector3(x+dx,1.5,.026),Vector3(.092,3,.065),IRON,Kit.METAL)
		for s in [-1.,1.]:
			m.taper(Vector3(x+.39*s,.074,.081),2.85,.032,.032,ZINC,Kit.METAL)
			m.fine_detail = true
			for y in [.139,.92,2.19,2.86]:
				m.box(Vector3(x+.39*s,y,.063),Vector3(.121,.08,.134),IRON,Kit.METAL)
			m.box(Vector3(x+.618*s,1.02,.126),Vector3(.525,.044,.048),OCHRE,Kit.PAINT)
			m.fine_detail = false
		m.fine_detail = true
		m.lettering("РП "+str(i+21),Vector3(x+.93,2.43,.008),.751,.19,SNOW,Kit.PAINT)
	Kit.place(unit,m.bake(),"LockRods",46.)
