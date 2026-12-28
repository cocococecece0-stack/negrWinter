extends RefCounted
## Both street elevations share one surface. Keep through-arcades clear.
const Kit = preload("res://native/architecture_mesh.gd")
const Profile = preload("res://native/aurelia_art/envelope.gd")
const RAIL := Color("303c43")
const LAMP := Color("ffdda3")
const NAMES := [["TRUST","EXCHANGE","GRANT & CO","CAPITAL"],["ROAST","WORKS","MERCANTILE","COPPER"],["BLOOM","ATRIUM","GARDENS","GROVE"],["BAY","PIER","PACIFIC","HARBOR"]]
var stock := {}

func replace(node: MeshInstance3D, city):
	if not node.name.begins_with("StreetCorner") and not node.name.begins_with("@MeshInstance3D"): return
	var original = city.fronts.cache.find_key(node.mesh)
	if original==null or original.x!=2: return
	var p: Vector3 = node.get_parent().position
	var area := int(p.x>=8200.)+2*int(p.z>=200.)
	var key := Vector3i(area,original.z,original.w)
	if not stock.has(key): stock[key] = build(area,key.y>0,key.z)
	node.mesh = stock[key]
	node.material_override = city.chapter.art.lobby
	node.set_meta("retail",area)

static func build(area: int, arcade: bool, variant: int) -> Mesh:
	var m := Kit.new()
	m.lod_error = .063
	var trim: Color = [Color("b49360"),Color("c38964"),Color("819984"),Color("9daebb")][area]
	for side in 2:
		var style := (variant+side)%4
		var b := Basis(Vector3.UP,side*PI*.5)
		m.pose = Transform3D(b,b.z*10.)
		var head := 5.67 if arcade else 4.16
		Profile.course(m,head+.34,10.04,.48,trim,Kit.METAL)
		m.jamb(Vector3(0,head,.18),Vector3(20.,.62,.41),RAIL,Kit.METAL)
		var width := 4. if style==1 else 2.86
		var center := (style%3-1)*4.62
		if not arcade:
			var bays: int = [8,6,10,9][area]
			var spacing := 20./bays
			var door := clampi(roundi((center+10.)/spacing-.5),1,bays-2)
			center = (door+.5)*spacing-10.
			for k in bays:
				var x := (k+.5)*spacing-10.
				var z := .041 if k==door else .163
				m.jamb(Vector3(x,1.942,z),Vector3(spacing,3.82,.033),Color("547581"),Kit.GLASS)
				m.jamb(Vector3(x,2.67,z+.033),Vector3(spacing,.103,.103),RAIL,Kit.METAL)
				if k==door:
					m.jamb(Vector3(x,1.34,z+.05),Vector3(.085,2.63,.104),trim,Kit.METAL)
					for sign_x in [-1.,1.]:
						var pull := Vector3(x+sign_x*.126,1.19,z+.155)
						m.beam(pull-Vector3.UP*.42,pull+Vector3.UP*.42,.035,.046,trim)
						for y in [-.385,.385]:
							m.jamb(pull+Vector3(0,y,-.062),Vector3(.033,.038,.12),trim,Kit.METAL)
				else:
					m.jamb(Vector3(x,.175,.16),Vector3(spacing,.35,.226),RAIL,Kit.STONE)
			for k in bays+1:
				var solid := (k+style)%3==0 or k==0 or k==bays
				Profile.pier(m,spacing*k-10.,.02,3.97,.14 if solid else .044,.43 if solid else .243,trim if solid else RAIL,Kit.STONE if solid and area!=3 else Kit.METAL)
		m.box(Vector3(center,head-.388,.71),Vector3(width*2.,.128,1.45),RAIL,Kit.METAL)
		m.fine_detail = true
		m.lettering(NAMES[area][style],Vector3(center,head,.402),width*1.39,.33,LAMP)
		for s in [-1.,1.]:
			var q := Vector3(center+s*(width-.22),head-.351,1.25)
			m.beam(q,q+Vector3(0,1.04,-1.09),.041,.043,trim)
			m.box(q+Vector3(-s*.53,-.108,-.24),Vector3(.8,.023,.098),LAMP,Kit.LIGHT)
		m.fine_detail = false
	return m.bake()
