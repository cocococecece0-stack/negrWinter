extends RefCounted
## Furniture is baked into each corner template once. Same close-only index set,
## no transform buffers, opaque bundles or timers on the individual buildings.
const Kit = preload("res://native/architecture_mesh.gd")
const Parts = preload("res://native/morozov_facades/parts.gd")
const ZINC = Color("9a9c99")
const IRON = Color("374754")
const OAK = Color("99744e")
const ICE = Color("d5e0e6")

static func cast_seat(m: Kit, parts: Parts, x: float):
	# Use the simplified cast-arm joinery away from the hero stop. The trim
	# atlas expects wood cell 2 and metric repeats, not the prop UV strips.
	if not parts.sources.has("seat"):
		var source: Mesh = load("res://assets/morozov_props/mobile_far/seat.obj")
		parts.sources["seat"] = source.surface_get_arrays(0)
	var buffers: Array = parts.sources["seat"]
	var vertices: PackedVector3Array = buffers[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = buffers[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = buffers[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = buffers[Mesh.ARRAY_COLOR]
	var first := m.vertices.size()
	var frame := m.pose.translated_local(Vector3(x,0,.167))
	for i in vertices.size():
		var p := vertices[i]
		m.vertices.append(frame*p)
		m.normals.append(frame.basis*normals[i])
		var channel := floori(uv[i].x/32.)
		if channel==3:
			m.finishes.append(Vector2(Parts.WOOD+.5+p.x/16.,(p.z-p.y)*.5))
			m.colors.append(colors[i])
		else:
			m.finishes.append(Vector2(Kit.SNOW if channel==4 else Kit.METAL,0))
			m.colors.append(ICE if channel==4 else IRON)
	for idx in buffers[Mesh.ARRAY_INDEX]: m.indices.append(first+idx)

static func loading(m: Kit, x: float, district: int, alt: bool):
	# Two-way pallet, three bearers, tied stock and a broken cap of snow.
	var p := Vector3(x,0,.743)
	for j in [-1.,0.,1.]:
		m.box(p+Vector3(j*.73,.084,0),Vector3(.123,.154,1.144),OAK,Kit.ASH)
	for j in 6:
		m.box(p+Vector3(0,.19,.189*j-.47),Vector3(1.812,.055,.17),OAK,Kit.ASH)
	if district in [2,6]:
		# Open-ended stock. Turn the swept shells along the wall.
		var rest := m.pose
		m.pose = rest*Transform3D(Basis(Vector3.BACK,-PI*.5),p+Vector3(-.88,0,0))
		for centre in [Vector3(-.423,0,-.214),Vector3(-.423,0,.214),Vector3(-.78,0,0)]:
			m.taper(centre,1.764,.202,.202,IRON,Kit.OXIDE,10)
			for y in [.19,1.52]:
				m.taper(centre+Vector3.UP*y,.063,.216,.216,ZINC,Kit.METAL,10)
		m.pose = rest
		m.box(p+Vector3(-.19,.977,0),Vector3(1.102,.054,.189),ICE,Kit.SNOW)
	else:
		var tone := Color("82603f") if alt else Color("596965")
		for i in [-1.,1.]:
			var q := p+Vector3(i*.415,.648,0)
			m.box(q,Vector3(.814,.863,.974),tone,Kit.ASH)
			for s in [-1.,1.]:
				m.box(q+Vector3(.292*s,.004,0),Vector3(.057,.883,.991),IRON,Kit.METAL)
			m.box(q+Vector3(.058,.447,-.026),Vector3(.67,.054,.921),ICE,Kit.SNOW)
	m.jamb(Vector3(x,1.74,.13),Vector3(.72,.36,.079),Color("d09835"),Kit.PAINT)
	m.lettering(["","","ЦЕХ","СКЛАД","","","ТЭЦ","Б-2"][district],Vector3(x,1.74,.175),.61,.194,IRON,Kit.METAL)

static func litter(m: Kit, p: Vector3):
	# Folded cardboard and a crushed tin tucked under the bin lip.
	var a := p+Vector3(-.331,.017,.169)
	var b := a+Vector3(-.268,0,.042)
	var edge := Vector3(.019,.021,.116)
	m.face(b,b+edge,a+edge,a,Color("9a8362"),Kit.CLOTH)
	m.face(b-edge*.6,b,a,a-edge*.6,Color("ad996e"),Kit.CLOTH)
	m.taper(p+Vector3(.166,.002,.23),.09,.044,.031,ZINC,Kit.METAL,5)
