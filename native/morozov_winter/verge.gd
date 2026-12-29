extends RefCounted
## The 100 m lamp and lot registry is the only source of transforms.
## No new physics bodies, tile RNG calls, lamp sockets or per-tile nodes.
const Kit = preload("res://native/morozov_props/kit.gd")
var previous_tier := {}
var trees: Array[Transform3D] = []
var sedges: Array[Transform3D] = []
var bare: Array[Transform3D] = []
var shoots: MultiMeshInstance3D
var twigs: MultiMeshInstance3D
var lines: Array[Transform3D] = []
var grove: MultiMeshInstance3D
var crown: MultiMeshInstance3D
var skyline: MultiMeshInstance3D
var wires: MultiMeshInstance3D

func _batch(owner: Node, label: String, mesh: Mesh) -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = mesh
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner.add_child(batch)
	return batch

func rebuild(owner: Node, city, lamps: Dictionary):
	lines.clear()
	trees.clear()
	bare.clear()
	sedges.clear()
	previous_tier.clear()
	for group in [grove,crown,skyline,shoots,twigs]:
		if group: Kit.fill(group,[])
	if wires: Kit.fill(wires,[])
	if lamps.is_empty(): return
	if not grove:
		var tree = city.scene.get_node_or_null("StreetDressing/Fir_-1_0_0_far")
		var close = city.scene.get_node_or_null("StreetDressing/Fir_-1_0_0_near")
		if tree and close:
			const Sedge = preload("res://native/vegetation/sedge.gd")
			shoots = _batch(owner,"DryGrass",Sedge._tuft(Sedge.Site.FROST))
			twigs = _batch(owner,"WinterCoppice",preload("res://native/vegetation/wood.gd").bare())
			shoots.add_to_group(&"brush_sites")
			shoots.set_meta(&"brush_roots",sedges)
			shoots.extra_cull_margin = .54
			twigs.extra_cull_margin = .34
			crown = _batch(owner,"LowerBoughs",close.multimesh.mesh)
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			skyline = _batch(owner,"FirHorizon",_horizon(tree.multimesh.mesh))
			grove = _batch(owner,"OuterVerge",tree.multimesh.mesh)
			grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not wires: wires = _batch(owner,"FeederSpans",_span())
	for id in lamps:
		# Buried service at the airfield and the campus. For the older
		# streets, connect real pairs within a tile, never span a gap.
		if id in [4,7]: continue
		for pose: Transform3D in lamps[id]:
			var local := pose.origin-100.*(pose.origin/100.).round()
			if absf(local.z+39.)>.01 and absf(local.z-19.)>.01: continue
			if absf(pose.origin.x)<10. and absf(pose.origin.z)<50.: continue
			lines.append(Transform3D(Basis.IDENTITY,pose.origin))
	if not grove: return
	for cell: Vector2i in city.tiles:
		if cell in [Vector2i.ZERO,Vector2i(0,1)]: continue # planted M10
		var tile: Vector3 = city.tiles[cell].position
		var area: int = city.region(tile)
		if area>=8: continue
		for side in [-1,1]:
			if area==7 and side>0: continue # keep the runway clear
			for end in [-1,1]:
				var n := hash(Vector3i(cell.x,cell.y,side+end*2))
				if area in [2,3,6] and n%3==0: continue
				# The nearest building ends at 41 m. Work on the verge
				# outside its return and clear of the 10.6 m footpath.
				var p := tile+Vector3(side*(14.25+.31*(n%5)),-.115,end*(45.+.35*((n>>3)%5)))
				var s := .41+.029*((n>>7)%7)
				trees.append(Transform3D(Basis(Vector3.UP,n%23*.72).scaled_local(Vector3(s,s*1.13,s)),p))

		# Pair the trees in sheltered rear courts. The trunk line clears
		# the widest wall (41 m), the service stairs and all 16 M10 plots.
		if area in [0,1,4,5]:
			for lot in city.tiles[cell].get_meta("parcels"):
				if lot.frontage!=1: continue
				var side := preload("res://native/urban_art/curb.gd").garden_side(lot)
				for j in 2:
					var p := tile+Vector3(signf(lot.base.x)*45.82,-.113,lot.base.z+side*(6.73-3.68*j))
					var scale := .43+.091*j
					trees.append(Transform3D(Basis(Vector3.UP,(lot.seed%9)+1.86*j).scaled_local(Vector3.ONE*scale),p))

	# Sparse grass at established tree pits, never the runway or the road.
	for tree in trees:
		_understorey(tree.origin)
	if city.tiles.has(Vector2i.ZERO):
		for tree: Transform3D in city.scene.get_node("StreetDressing").fir_plots:
			_understorey(Vector3(tree.origin.x,-.115,tree.origin.z),true)

func _understorey(p: Vector3, m10 := false):
	var phase := p.x*.37+p.z*.91
	if sin(phase)>.34:
		var at := p+Vector3(.78*signf(p.x),0,.81)
		var s := .134+.023*cos(phase)
		bare.append(Transform3D(Basis(Vector3.UP,phase).scaled_local(Vector3(s,s,s)),at))
	for j in 3:
		var a := phase+.47*j
		var s := .69+.28*sin(phase+j*1.16)
		var at := p+Vector3(cos(a)*.66,0,sin(a)*.65)
		if m10 and absf(p.x)<11.:
			# The old outer toe (11.02 m) ran through the rooms' side walls.
			# Follow the exposed inner toe below the new eight planting sites.
			at.x = signf(p.x)*(7.44+.14*sin(a*1.7))
			at.z = p.z+.57*(j-1)+.11*cos(phase)
		sedges.append(Transform3D(Basis(Vector3.UP,a).scaled_local(Vector3(s,s*1.17,s)),at))

func visible(eye: Vector3, planes: Array[Plane]):
	if wires: Kit.fill(wires,_select(lines,eye,planes,Vector3(0,5.,10.),11.,61.))
	if not grove: return
	Kit.fill(shoots,_select(sedges,eye,planes,Vector3.UP*.16,1.36,22.))
	Kit.fill(twigs,_select(bare,eye,planes,Vector3.UP*.75,2.,31.))
	var tiers := [[],[],[]]
	var close := 12. if Kit.Visual.mobile() else 19.
	for pose: Transform3D in _select(trees,eye,planes,Vector3(0,2.4,0),4.2,67.):
		var d := eye.distance_squared_to(pose.origin)
		var last: int = previous_tier.get(pose.origin,-1)
		var inner := close+(.8 if last==0 else -.8 if last>0 else 0.)
		var outer := 36.+(-1.45 if last==2 else 1.45 if last>=0 else 0.)
		var tier := 0 if d<inner*inner else 1 if d<outer*outer else 2
		previous_tier[pose.origin] = tier
		tiers[tier].append(pose)
	Kit.fill(crown,tiers[0])
	Kit.fill(grove,tiers[1])
	Kit.fill(skyline,tiers[2])

# At distance keep the full needled silhouette, remove internal branches.
static func _horizon(source: Mesh) -> ArrayMesh:
	var trunk := CylinderMesh.new()
	trunk.height = 9.8
	trunk.top_radius = .035
	trunk.bottom_radius = .21
	trunk.radial_segments = 6
	trunk.rings = 0
	trunk.cap_top = false
	trunk.cap_bottom = false
	var stem := SurfaceTool.new()
	stem.begin(Mesh.PRIMITIVE_TRIANGLES)
	stem.append_from(trunk,0,Transform3D(Basis.IDENTITY,Vector3.UP*4.88))
	var result := stem.commit()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(1))
	for slot in 2: result.surface_set_material(slot,source.surface_get_material(slot))
	return result

static func _select(poses: Array[Transform3D], eye: Vector3, planes: Array[Plane],
		offset: Vector3, guard: float, end: float) -> Array:
	var shown := []
	for transform in poses:
		var centre := transform.origin+offset
		if centre.distance_squared_to(eye)>end*end: continue
		var inside := true
		for plane in planes:
			if plane.distance_to(centre)>guard:
				inside = false
				break
		if inside: shown.append(transform)
	return shown

static func _span() -> ArrayMesh:
	var mesh := preload("res://native/architecture_mesh.gd").new()
	for z in [0.,20.]:
		mesh.box(Vector3(0,5.18,z),Vector3(.65,.082,.122),Color.WHITE)
		for sign_x in [-1.,1.]:
			mesh.taper(Vector3(.218*sign_x,5.21,z),.135,.064,.049,Color.WHITE,mesh.METAL,6)
	for sign_x in [-1.,1.]:
		var last := Vector3(.218*sign_x,5.32,0.)
		for i in range(1,7):
			var t := i/6.
			var point := Vector3(last.x,5.32-4.*t*(1.-t)*(.39+.037*sign_x),20.*t)
			mesh.beam(last,point,.026,.026,Color.WHITE)
			last = point
	var span := mesh.bake()
	var jacket := StandardMaterial3D.new()
	jacket.albedo_color = Color("35393b")
	jacket.roughness = .74
	span.surface_set_material(0,jacket)
	return span
