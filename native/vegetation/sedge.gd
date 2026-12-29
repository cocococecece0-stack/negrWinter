extends RefCounted
## Small closed planting sites only. World positions and blade shapes never
## consume the gameplay generator's random stream. No transparent overdraw.
const BLADE = preload("res://native/vegetation/sedge.gdshader")
enum Site { FROST, BED, WATER, STONE }
# Root, leaf and spent-tip swatches. Converted once per blade, never per frame.
const COLORS := [
	["51462f","a59462","bcab86"], # last season's bent fescue and straw
	["34452c","677e46","a79b65"], # combed tufts in planted city beds
	["364c3b","587b4f","76704a"], # short rush leaves among the wetter shrubs
	["494232","79724f","aa936b"]] # sunless, narrow masonry joints
# Radius, nominal height, outward arch in metres, blade half-width.
const FORM := [
	Vector4(.082,.40,.15,.008), Vector4(.116,.34,.23,.012),
	Vector4(.076,.43,.095,.013), Vector4(.053,.26,.11,.0065)]
# Fast mode, oscillation rate, flutter and recovery overshoot. Dormant
# straw and low wall tufts yield less than reeds on the canal bank.
const RESPONSE := [
	Vector4(.78,1.44,.23,.061), Vector4(.95,1.83,.32,.097),
	Vector4(.66,1.25,.26,.083), Vector4(.89,1.67,.18,.052)]
const YIELD_METRES := [.097,.131,.153,.068]
const LEAVES := [12,17,13,10]
const HEADS := [2,0,2,2]
# All loaded beds of one habitat reuse the same immutable mesh/material.
# Weak references let the renderer release it when the last sector departs.
static var prototypes: Dictionary = {}

static func _vertex(st: SurfaceTool,p: Vector3,n: Vector3,uv: Vector2,c: Color):
	st.set_normal(n)
	st.set_uv(uv)
	st.set_color(Color(c.r,c.g,c.b,1.))
	st.add_vertex(p)

static func _tuft(site: int) -> ArrayMesh:
	if prototypes.has(site):
		var existing := (prototypes[site] as WeakRef).get_ref() as ArrayMesh
		if existing: return existing
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := ShaderMaterial.new()
	mat.shader = BLADE
	mat.set_shader_parameter("blade_response",RESPONSE[site])
	mat.set_shader_parameter("yield_metres",YIELD_METRES[site])
	st.set_material(mat)
	var f: Vector4 = FORM[site]
	var root := Color(COLORS[site][0]).srgb_to_linear()
	var green := Color(COLORS[site][1]).srgb_to_linear()
	var dry := Color(COLORS[site][2]).srgb_to_linear()
	for i: int in LEAVES[site]:
		var t := sqrt((i+.4)/float(LEAVES[site]))
		var a := i*2.39996+.24*sin(i*2.71+site)
		var axis := Vector3(cos(a),0.,sin(a))
		var side := Vector3(-axis.z,0.,axis.x)
		var start := axis*f.x*t
		var h := f.y*(1.-.40*t+.16*sin(i*4.77))
		var spread := f.z*(.28+1.05*t)
		var cant := Vector3(.05,0.,-.013) if site==Site.FROST else Vector3.ZERO
		if site==Site.STONE: # Growth follows the crevice instead of a round rosette.
			start.z *= .24
			axis.z *= .44
		var knee := start+axis*spread*.31+Vector3.UP*h*.72+cant*.36
		var tip := start+axis*spread+Vector3.UP*h*(1.08-.34*t)+cant
		if site==Site.FROST and i%3==1: # Older blades folded at snow height.
			tip.y = knee.y-.035
			tip += axis*.087
		if site==Site.BED: tip += side*.037*sin(a+.76)
		var width := f.w*(.92+.27*cos(i*5.71))
		var wl := side*width
		var wk := (side*cos(.36)+Vector3.UP*sin(.36))*(width*.72)
		var positions := [start-wl,start+wl,knee-wk,knee+wk,tip]
		var edge := dry if i%5==0 else green.lerp(dry,.16+.17*t)
		for j in [0,2,1,1,2,3,2,4,3]:
			var u: float = [0.,0.,.57,.57,1.][j]
			var c := root.lerp(green,.17+.83*u) if j<4 else edge
			var n := (axis*.67+Vector3.UP*(.44+.6*u)+side*(.16 if j%2 else -.16)).normalized()
			_vertex(st,positions[j],n,Vector2(.5 if j==4 else float(j%2),u),c)
	for k: int in HEADS[site]:
		# Two spent culms, each 6 triangles: stem ribbon and a folded seed spike.
		# The head has the same growth coordinate as the stalk where they join.
		var a := .57+2.93*k+.39*site
		var axis := Vector3(cos(a),0,sin(a))
		var side := Vector3(-axis.z,0,axis.x)
		var start := axis*f.x*(.23+.13*k)
		var h := f.y*(1.12+.14*k)
		var head := start+Vector3.UP*h+axis*(.055+.031*k)
		var mid := head+axis*.011+Vector3.UP*.042
		var tip := mid+axis*.025+Vector3.UP*.049
		var w := .014 if site==Site.WATER else .009
		var v := [start-side*.0034,start+side*.0034,head-side*.003,head+side*.003,
			head,mid-side*w,mid+axis*w*.73,mid+side*w,tip]
		for j in [0,2,1,1,2,3,4,5,6,4,6,7,5,8,6,6,8,7]:
			var u: float = [0.,0.,.82,.82,.82,.91,.91,.91,1.][j]
			var c := root if j<2 else green.lerp(dry,.64) if j<4 else dry*(.75 if j==6 else 1.)
			_vertex(st,v[j],(axis+Vector3.UP*.54).normalized(),Vector2(.5,u),c)
	st.index()
	var result := st.commit()
	prototypes[site] = weakref(result)
	return result

static func batch(parent: Node3D, site: int, points: Array[Vector3], reach: float, scale := 1.) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.mesh = _tuft(site)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = points.size()
	for i in points.size():
		var p := points[i]
		var t := p.x*5.37+p.z*2.67
		var size := scale*(.94+.21*sin(t))
		var axes := Basis(Vector3.UP,t).scaled_local(Vector3(size,size*(.97+.23*cos(t)),size))
		mm.set_instance_transform(i,Transform3D(axes,p))
	var node := MultiMeshInstance3D.new()
	node.name = "Sedge"
	node.add_to_group(&"brush_sites")
	node.set_meta(&"brush_roots",PackedVector3Array(points))
	node.multimesh = mm
	node.extra_cull_margin = .53
	node.visibility_range_end = reach
	node.visibility_range_end_margin = 1.5
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func court(body: Node3D, ward: int):
	var points: Array[Vector3] = []
	# Terrace floor is -0.10 m. Follow the plinths outside the through arches.
	for side in [-1.,1.]:
		for x in [4.18,6.86,9.92,11.26]:
			for j in 3:
				if (ward+j+int(x))%4==0: continue
				points.append(Vector3(side*(x+.17*j),-.107,79.57-.055*sin(x*3.+ward+j)))
		for k in 4:
			points.append(Vector3(side*27.48,-.107,74.+5.47*k+ward))
	batch(body,Site.STONE,points,31.,.66)
