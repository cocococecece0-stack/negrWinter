extends RefCounted
const Stock = preload("res://native/streetside/stock.gd")
const Kit = preload("res://native/xinhai_joinery.gd")
const GILT = Color("cb9145")
const LACQUER = Color("8e291f")
const BAMBOO = Color("546637")
const LINEN = Color("e4c69c")

static func terrace(body: Node3D, origin: Vector3, index: int):
	var bank := signf(origin.z)
	var unit := Stock.zone(body,"TeaService",Stock.at(origin+Vector3.UP*3.542))
	var tables := []
	var service := []
	var stools := []
	var pots := []
	var m := Kit.new()
	m.lod_error = .052
	for j in (2 if index==0 else 1):
		var p := Vector3(-5.1+3.76*j+.37*index,0,bank*1.185)
		tables.append(Stock.at(p,.07*j))
		service.append(Stock.at(p+Vector3(.035,.498,0),.77*j-.24*bank))
		for side in [-1.,1.]:
			stools.append(Stock.at(p+Vector3(side*.79,0,-.09*bank),-side*1.42+.08*j,.68))
	for x in [-7.36,1.36]:
		var p := Vector3(x,0,bank*1.39)
		pots.append(Stock.at(p,x*.11))
		_plant(m,p)
	Stock.put(unit,"salon","Table",tables)
	Stock.put(unit,"salon","Tea",service,11.)
	Stock.put(unit,"salon","Seat",stools,24.)
	Stock.put(unit,"salon","Pot",pots,26.)
	Kit.place(unit,m.bake(),"DwarfBamboo",25.)

static func _plant(m: Kit, p: Vector3):
	for j in 5:
		var axis := Vector3(cos(j*2.4),0,sin(j*2.4))
		var root := p+Vector3.UP*.31+axis*.059
		var tip := root+Vector3.UP*(.66+.18*sin(j+p.x))+axis*(.049+.051*j)
		m.fine_detail = false
		m.beam(root,tip,.017,.016,BAMBOO,Kit.ASH)
		for k in 5:
			m.fine_detail = k<2
			var node := root.lerp(tip,.28+.175*k)
			var out := axis.rotated(Vector3.UP,1.1 if k%2 else -.69)
			var spine := node+out*.122+Vector3.UP*.074
			var edge := out.cross(Vector3.UP)*.033
			var point := spine+out*.164-Vector3.UP*(.079+.032*sin(j+k))
			var tint := Color("42654a").lightened(.042*k)
			for s in [-1.,1.]:
				var ridge: Vector3 = spine+edge*s-Vector3.UP*.019
				m.face(node,ridge,point,spine,tint,Kit.PAINT)
				m.face(spine,point,ridge,node,tint.darkened(.16),Kit.PAINT)
	m.fine_detail = false

# Inherit the tea-house pose, day/rain uniforms, carved wood and glazed tile samples.
static func valance(m):
	m.fine_detail = true
	for side in [-1.,1.]:
		var x: float = side*3.86
		m.box(Vector3(x,3.91,1.52),Vector3(2.96,.075,.084),LACQUER,Kit.ASH)
		for dx in [-1.34,1.34]:
			m.taper(Vector3(x+dx,3.841,1.52),.764,.029,.024,GILT,Kit.METAL)
			m.beam(Vector3(x+dx,3.93,1.52),Vector3(x+dx-.39*side,4.53,1.36),.043,.045,GILT)
		for j in 5:
			var centre: float = x+(j-2)*.56
			var tint := LACQUER if j!=2 else Color("1f554d")
			for k in 6:
				var a := Vector3(centre-.264+.088*k,3.89,1.562+.046*sin(k*2.14))
				var b := Vector3(a.x+.088,3.89,1.562+.046*sin((k+1)*2.14))
				var fall := Vector3(.032,-.711-.053*cos(j+side),.057)
				var c := b+fall-Vector3.UP*(.062*sin((k+1)*PI/6.))
				var d := a+fall-Vector3.UP*(.062*sin(k*PI/6.))
				m.face(a,d,c,b,tint,Kit.CLOTH)
				m.face(b,c,d,a,tint,Kit.CLOTH)
				m.strip(d+Vector3(0,.058,.004),c+Vector3(0,.058,.004),.022,Vector3.BACK,LINEN,Kit.CLOTH)
		# Pierced brass lozenge and a lapped ceramic sill above each drop.
		for j in 10:
			var p := Vector3(x+(j-4.5)*.296,4.61,1.53)
			m.box(p,Vector3(.291,.115,.48),Color("2b4949"),Kit.TILE,Basis(Vector3.RIGHT,.17))
		for s in [-1.,1.]:
			var corner := Vector3(x+.173*s,3.57,1.66)
			m.beam(Vector3(x,3.755,1.61),corner,.026,.021,GILT)
			m.beam(corner,Vector3(x,3.385,1.63),.026,.021,GILT)
	m.fine_detail = false

static func bridge(m: Kit, anchor: Vector3, side: float):
	m.fine_detail = true
	m.taper(anchor+Vector3.UP*.91,.138,.104,.072,GILT,Kit.METAL)
	m.taper(anchor+Vector3.UP*1.048,.083,.072,.008,LACQUER,Kit.PAINT)
	for dy in [-.092,.092]:
		m.box(anchor+Vector3.UP*dy,Vector3(.157,.036,.153),GILT,Kit.METAL)
	var pivot := anchor+Vector3.RIGHT*side*.074
	for j in 8:
		var a := j*PI*.25
		var b := a+PI*.25
		m.beam(pivot+Vector3(0,cos(a),sin(a))*.178,pivot+Vector3(0,cos(b),sin(b))*.178,.025,.026,GILT)
	m.fine_detail = false

static func bay(shed: Node3D, service: bool):
	var unit := Stock.zone(shed,"Rigging")
	Stock.put(unit,"dock","Spanner",[Stock.at(Vector3(2.29,.901,1.197),.68 if service else -1.16)],10.)
	# The centre column occupies x=0. The gap between the bench and the
	# adjacent container is 1.22 m wide, outside the crane rails.
	if service:
		Stock.put(unit,"dock","Welder",[Stock.at(Vector3(6.,-.064,.86),-.14)])
	else:
		Stock.put(unit,"dock","Tools",[Stock.at(Vector3(6.,-.064,.706),PI*.5)])
	var m := Kit.new()
	m.lod_error = .046
	var loads := []
	for j in 2:
		var p := Vector3(-9.81+j*1.63,2.02,.575)
		m.pose = Stock.at(p,.03-.05*j)
		_pallet(m,j+int(service)*2)
		for k in 2:
			loads.append(m.pose*Stock.at(Vector3(0,.148,-.286+.572*k),PI*.5))
	Kit.place(unit,m.bake(),"ExportSkids",34.)
	Stock.put(unit,"dock","Case",loads,34.)

static func _pallet(m: Kit, number: int):
	m.fine_detail = false
	var timber := Color("976746")
	for x in [-.6,0.,.6]:
		m.box(Vector3(x,.061,0),Vector3(.098,.122,1.19),timber,Kit.ASH)
	for j in 7:
		var z := (j-3)*.174
		m.box(Vector3(0,.135,z),Vector3(1.373,.026,.141),timber.lightened(.031*(j%4)),Kit.ASH)
	for x in [-.404,.404]:
		m.box(Vector3(x,.62,0),Vector3(.039,.017,1.119),GILT,Kit.METAL)
		for s in [-1.,1.]:
			m.box(Vector3(x,.37,.554*s),Vector3(.039,.505,.014),GILT,Kit.METAL)
	m.fine_detail = true
	m.box(Vector3(0,.369,.564),Vector3(.49,.178,.018),LINEN,Kit.PAINT)
	m.lettering("HX "+str(51+number),Vector3(0,.369,.576),.446,.126,Color("26342d"),Kit.PAINT)
	for x in [-.6,.6]:
		for j in 7:
			m.box(Vector3(x,.15,(j-3)*.174),Vector3(.017,.006,.017),Color("423728"),Kit.METAL)
