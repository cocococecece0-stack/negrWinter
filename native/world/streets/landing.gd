extends RefCounted
## West quay. Keep the reference moorings and both kerb cuts. The pier
## starts outside the last urban tile, at the opening between granite bays.
const G=preload("res://native/country/geo.gd")
const K=preload("res://native/architecture_mesh.gd")
const Quay=preload("res://native/aurelia_art/promenade.gd")
const WOOD=Color("89684c")
const IRON=Color("39434b")
const PAINT=Color("9f6741")
const STOP=Color("bcaa92")
const Z=304.5
const WIDTH=3.4
const LENGTH=42.
const TOP=.016

static func root_y(at:Vector3) -> float:
	var p:=G.xz(at+G.SHIFT[1])
	return minf(G.height(p),G.floor_at(p))-G.SHIFT[1].y-.68

static func solid(body:StaticBody3D,at:Vector3,size:Vector3):
	var shape:=BoxShape3D.new()
	shape.size=size
	var owner:=body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,Transform3D(Basis.IDENTITY,at))
	body.shape_owner_add_shape(owner,shape)

static func install(site:Node3D):
	G.prepare()
	var pier:=StaticBody3D.new()
	pier.name="WestLanding"
	site.add_child(pier)
	pier.position=Vector3(G.CITY[1].position.x-G.SHIFT[1].x,TOP,Z)
	var m:=K.new()
	m.lod_error=.074
	var span:=Vector3(-LENGTH*.5,-.142,0)
	var size:=Vector3(LENGTH,.284,WIDTH)
	# One continuous tread, without per-board collision or submerged
	# phantom barriers. Piles are pinned to the same triangle as the shore.
	solid(pier,span,size)
	m.box(span-Vector3.UP*.036,size-Vector3.UP*.072,IRON,K.METAL)
	m.box(span+Vector3.UP*.105,Vector3(LENGTH,.074,WIDTH),WOOD,K.PARQUET)
	for side:float in [-1.,1.]:
		var z:=side*1.61
		solid(pier,Vector3(-21.,.535,z),Vector3(42.,1.07,.12))
		for h:float in [.26,.62,1.04]:
			m.box(Vector3(-21.,h,z),Vector3(42.,.067,.08),IRON,K.METAL)
		for j in 15:
			var at:=Vector3(-.18-2.97*j,0,z)
			var root:=root_y(at+pier.position)-TOP
			m.taper(at,.99,.055,.041,IRON,K.METAL,6)
			if j%2==0:
				m.taper(at+Vector3.UP*root,.29-root,.19,.18,WOOD,K.PARQUET,8)
				m.taper(at+Vector3.UP*.235,.096,.198,.203,PAINT,K.METAL)
				m.fine_detail=true
				m.taper(at+Vector3.UP*.32,.05,.198,.052,STOP,K.METAL)
				if j>=8:
					m.beam(at-Vector3.UP*.82,at+Vector3(1.45,-.21,0),.14,.16,IRON)
				m.fine_detail=false
			if j>=10:
				var edge:=at+Vector3(0,-.94,.24*side)
				m.taper(edge,.78,.1,.12,IRON,K.METAL)
				m.beam(edge+Vector3.UP*.73,at-Vector3.UP*.09,.065,.07,IRON)
	solid(pier,Vector3(-41.93,.535,0),Vector3(.13,1.07,WIDTH))
	for h:float in [.26,.62,1.04]:
		m.box(Vector3(-41.93,h,0),Vector3(.13,.07,WIDTH),IRON,K.METAL)
	m.fine_detail=true
	for j in 149:
		m.face(Vector3(-.28*j,.002,-1.69),Vector3(-.28*j-.014,.002,-1.69),Vector3(-.28*j-.014,.002,1.69),Vector3(-.28*j,.002,1.69),IRON,K.PARQUET)
	m.fine_detail=false
	preload("foreshore.gd").install(pier,m)
	Quay.finish(pier,m,"Breakwater",Quay.material())
