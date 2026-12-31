extends RefCounted
## Positive local Z faces the road, including on the four mirrored routes.
const Kit = preload("res://native/morozov_props/kit.gd")
const Print = preload("res://native/architecture_mesh.gd")

static func receiver(origin: Vector3) -> Dictionary:
	var o := Vector3i((origin*1000.).round())
	var s := signi(o.x)
	var spec := {
		o+Vector3i(1840*s,620,0):Vector3i(1400,1350,2700),
		o+Vector3i(1840*s,1350,0):Vector3i(1470,90,2800),
		o+Vector3i(2200*s,1870,0):Vector3i(400,1000,2500)
	}
	for i in 6:
		spec[o+Vector3i(1980*s,1910,-1000+i*400)] = Vector3i(80,330,210)
	for i in 3:
		spec[o+Vector3i(1070*s,330+i*340,0)] = Vector3i(130,50,2200)
	return spec

static func fit_receiver(station: Node3D, id: int):
	var pose := Transform3D(Basis.IDENTITY,Vector3(0,0,-1.84))
	var relay := Kit.fixture(station,"Receiver","relay",id,pose,13. if Kit.Visual.mobile() else 21.,0.)
	var text := Print.new()
	text.lettering("ЛИНИЯ  М"+str(10+id),Vector3(0,1.594,-.124),.652,.064,Color("e5e2cc"),Print.PAINT)
	var plate := Print.place(relay,text.bake(),"CallSign",8.)
	plate.visibility_range_end_margin = 1.

static func panels(origin: Vector3) -> Dictionary:
	var o := Vector3i((origin*1000.).round())
	var s := signi(o.x)
	return {
		o+Vector3i(2700*s,1650,0):Vector3i(180,3500,6000),
		o+Vector3i(0,1600,-3000):Vector3i(5400,3400,160),
		o+Vector3i(1750*s,1600,3000):Vector3i(1900,3400,160),
		o+Vector3i(0,3190,0):Vector3i(420,120,2500)
	}

static func fit_panels(station: Node3D, id: int):
	var side := signf(station.position.x)
	# Mirror the structural mesh only. Type, bench and console each have
	# a positive basis so their controls and lettering never run backwards.
	var pose := Transform3D(Basis.from_scale(Vector3(side,1.,1.)),Vector3.ZERO)
	Kit.fixture(station,"Shelter","shelter",id,pose,23. if Kit.Visual.mobile() else 34.,0.)

static func waiting(station: Node3D, id: int):
	if id==0: preload("res://native/morozov_reference/north_detail.gd").shelter(station)
	var side := signf(station.position.x)
	var turn := Basis(Vector3.UP,side*PI*.5)
	var seat := Transform3D(turn.scaled_local(Vector3(.85,1.,1.)),Vector3(-side*2.784,-.09,-1.44))
	Kit.fixture(station,"Bench","seat",id,seat,14.,49.,Kit.Library.YARD)
	var board := Transform3D(turn,Vector3(-side*2.86,0,.599))
	var route := Kit.fixture(station,"Timetable","route",id,board,17.,52.)
	# Printed depot identifiers, in one surface. The network diagram shows
	# the three other districts in the same row of the existing city map.
	var m := Print.new()
	var paper := Color("ede8d8")
	var dark := Color("163040")
	var codes := ["СЕВЕРНЫЙ","СТАРЫЙ ВОКЗАЛ","СТАЛЕЛИТЕЙНЫЙ","РЕЧНОЙ ПОРТ",
			"АКАДЕМГОРОДОК","ТЕЛЕЦЕНТР","ТЭЦ","АЭРОДРОМ"]
	m.lettering("М "+str(id+10),Vector3(.219,2.431,.103),.922,.327,paper,Print.PAINT)
	m.lettering(codes[id],Vector3(0,1.955,.113),1.325,.128,paper,Print.PAINT)
	# Keep the stop name and number when the small connections drop out.
	m.lod_error = .034
	m.distant = m.indices.duplicate()
	for j in 3:
		var y := 1.699-j*.241
		var turn_id := 4*(id>>2)+(id+1+j)%4
		m.lettering(codes[turn_id],Vector3(-.081,y,.113),.642,.081,dark,Print.PAINT)
		m.lettering("М"+str(10+turn_id),Vector3(.516,y,.113),.292,.088,dark,Print.PAINT)
	var print_run := Print.place(route,m.bake(),"Routes",28.)
	print_run.visibility_range_end_margin = 1.
