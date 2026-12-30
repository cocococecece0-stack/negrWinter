extends RefCounted
## One wrap around a real corner, in the sector's 20 m frame. Y=0 is the
## first clear storey (second in Aurelia), Y=10 is the surveyed cornice.
## Profile goes from the +Z elevation round to the +X elevation.
const M = preload("res://native/architecture_mesh.gd")
const ZINC = Color("475a66")
const BRONZE = Color("98734b")
const CLAY = Color("924c3b")
const LIMESTONE = Color("c4b59d")
const GREEN = Color("40645e")
const GLASS = Color("486579")
const SNOW = Color("bdcbd3")

static func _wall(m: M, run: PackedVector3Array, bottom: float, top: float, col: Color, kind: int):
	var u := Vector3.UP*bottom
	var v := Vector3.UP*top
	for i in range(1,run.size()):
		var a := run[i-1]
		var b := run[i]
		m.face(a+u,b+u,b+v,a+v,col,kind)

# Horizontal returns between two offset contours. No floating fascia or
# coplanar fans on top of the original box.
static func _fold(m: M, inner: PackedVector3Array, outer: PackedVector3Array,
		y: float, up: bool, tint: Color, kind: int):
	var d := Vector3.UP*y
	for j in range(1,outer.size()):
		var a := inner[j-1]+d
		var b := outer[j-1]+d
		var c := outer[j]+d
		var e := inner[j]+d
		if up: m.face(a,b,c,e,tint,kind)
		else: m.face(e,c,b,a,tint,kind)

static func _profile(x: float, z: float, width: float, depth: float, bevel: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(x-width,0,z-.04),Vector3(x-width,0,z+depth-.17),
		Vector3(x-width+.17,0,z+depth),Vector3(x+depth-bevel,0,z+depth),
		Vector3(x+depth,0,z+depth-bevel),Vector3(x+depth,0,z-width+.17),
		Vector3(x+depth-.17,0,z-width),Vector3(x-.04,0,z-width)])

static func _sill(m: M, inner: PackedVector3Array, outer: PackedVector3Array, y: float,
		t: float, tint: Color, kind: int, winter: bool):
	_wall(m,outer,y,y+t,tint,kind)
	_fold(m,inner,outer,y,false,ZINC,M.METAL)
	_fold(m,inner,outer,y+t,true,SNOW if winter else ZINC,M.SNOW if winter else M.METAL)

static func _wrap(m: M, region: int, order: int):
	var works := region in [2,3,6,7,14]
	var historic := region in [1,9]
	var civic := region in [4,5,8,11]
	var timber := region in [12,13]
	var x := 13. if region>=12 else 10.
	var width := [1.34,2.17,1.82,2.72][order] as float
	var reveal := [.79,.96,1.13,.88][order] as float
	var cut := [.42,1.19,.77,1.32][order] as float
	if works:
		width = 1.08 if region!=7 else 1.52
		cut = .32
	elif region in [8,11]:
		width += .85
		reveal += .24
		cut += .64
	elif timber:
		cut = .36
		width = 1.37
	var stone: Color = [Color("8d999f"),CLAY,CLAY,ZINC,LIMESTONE,ZINC,
			Color("89664c"),Color("788789"),LIMESTONE,CLAY,GREEN,ZINC,
			Color("7e3726"),GREEN,ZINC][region]
	var trim := BRONZE if region in [8,9,12] else (GREEN if region==13 else ZINC)
	var solid := works or historic or timber or (region==0 and order==0)
	var kind := M.OXIDE if works else (M.ASH if timber else (12 if historic and order>1 else M.STONE))
	var start := .016
	var upper := 9.92
	# Radiator towers, folded bays and service stacks have different sections.
	var wall := _profile(x,10.,width,reveal,cut)
	var lip := _profile(x,10.,width+.11,reveal+.21,cut+.09)
	var root := _profile(x,10.,width-.19,.15,.22)
	_wall(m,wall,start,upper,stone if solid else GLASS,kind if solid else M.GLASS)
	_fold(m,root,wall,start,false,ZINC,M.METAL)
	_fold(m,root,wall,upper,true,SNOW if region<8 else trim,M.SNOW if region<8 else M.METAL)
	_sill(m,wall,lip,.01,.19,stone,kind,false)
	_sill(m,wall,lip,9.78,.23,LIMESTONE if historic else trim,M.STONE if historic else M.METAL,region<8)
	# Folded rather than painted-on piers. Reveal from face to metal stop
	# is 0.21 m in the standard bay. Omit small stops at the mesh index LOD.
	for i in [2,3,4,5]:
		var p := wall[i]
		var depth := .39 if works else .29
		var finish := M.ASH if timber else (M.STONE if historic else M.METAL)
		var col := stone if civic or timber else (LIMESTONE if historic else trim)
		m.box(p+Vector3(.045,5.,.055),Vector3(depth,9.77,depth+.04),col,finish)
	m.fine_detail = true
	if works:
		# Folded flanges on a vertical service trunk, oxide at the splice.
		for a in [2.24,6.84]:
			_wall(m,lip,a,a+.12,trim,M.METAL)
			_fold(m,wall,lip,a+.12,true,CLAY,M.OXIDE)
		for i in [2,5]:
			var p := wall[i]
			m.taper(p+Vector3(.143,.14,.15),9.67,.121,.121,stone,M.OXIDE,6)
	elif historic or timber or region in [0,10,11]:
		var count := 3 if region in [1,12] else (6 if region==11 else 4)
		for i in range(1,count):
			var y := i*9.8/count
			_sill(m,wall,lip,y,.15 if region!=11 else .061,stone if not historic else LIMESTONE,kind if not historic else M.STONE,false)
	else:
		for i in [2,4]:
			var shaft := wall[i].lerp(wall[i+1],.5)
			m.box(shaft+Vector3(.04,5.,.04),Vector3(.12,9.72,.14),trim,M.METAL)
	m.fine_detail = false

static func finish(m: M, region: int, order: int) -> ArrayMesh:
	m.pose = Transform3D.IDENTITY
	m.fine_detail = false
	if m.lod_error==0.:
		m.distant = m.indices.duplicate()
		m.lod_error = .093
	_wrap(m,region,order)
	var mesh := m.bake()
	# Use the same three resident plates on the two earlier sector styles
	# that otherwise use the generic indoor trim shader.
	if order<2 and region<12:
		var surface := ShaderMaterial.new()
		surface.shader = preload("res://native/urban_art/skin.gdshader")
		preload("res://native/architecture_identity/batches.gd").bind_plates(surface,"morozov" if region<8 else "aurelia")
		mesh.surface_set_material(0,surface)
	return mesh
