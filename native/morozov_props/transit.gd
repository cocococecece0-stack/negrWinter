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
