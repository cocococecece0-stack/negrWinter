extends RefCounted
## Existing hit body and save ID remain authoritative. The left-hand hinge
## belongs to the imported cabinet, not to the collision shape.
const Prop = preload("res://native/street_prop.gd")
const Kit = preload("res://native/architecture_mesh.gd")

static func install(parent: Node3D) -> MeshInstance3D:
	var cabinet := Prop.mount(parent,"power_box_01",Vector3(0,0,.09),38.,1.83)
	var steel := Color("4b5252")
	var outer := Color("475858")
	var m := Kit.new()
	m.lod_error = .049
	m.box(Vector3(0,-.09,-.108),Vector3(.75,1.1,.149),outer,Kit.OXIDE)
	m.box(Vector3(0,-1.17,-.04),Vector3(.77,.26,.48),Color("857f71"))
	for s in [-1.,1.]:
		m.taper(Vector3(s*.274,-1.1,-.09),.74,.046,.046,steel,Kit.METAL)
		m.taper(Vector3(s*.096,-1.12,.066),.71,.029,.029,Color("34383d"),Kit.METAL)
		m.taper(Vector3(s*.096,-.57,.066),.096,.05,.05,steel,Kit.OXIDE)
		m.taper(Vector3(s*.274,-1.04,-.09),.057,.076,.076,steel,Kit.METAL)
	m.box(Vector3(0,.49,0),Vector3(.83,.043,.49),steel,Kit.OXIDE)
	m.box(Vector3(0,.542,0),Vector3(.814,.067,.484),Color("d5e7ef"),Kit.SNOW)
	m.box(Vector3(0,-.555,-.002),Vector3(.61,.142,.062),Color("1d3953"),Kit.PAINT)
	m.lettering("ЩР  12",Vector3(0,-.555,.034),.49,.091,Color("f3e5c9"),Kit.PAINT)
	Kit.place(parent,m.bake(),"CableStand",42.)
	return cabinet.get_node("power_box_01_door") as MeshInstance3D
