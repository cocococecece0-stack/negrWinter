extends RefCounted
## Small closed planting sites only. World positions and blade shapes never
## consume the gameplay generator's random stream. No transparent overdraw.
const BLADE = preload("res://native/vegetation/sedge.gdshader")
enum Site { FROST, BED, WATER, STONE }
const COLORS := ["a79366","86a345","6c934a","948964"]

static func _tuft(site: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(COLORS[site]).srgb_to_linear()
	var mat := ShaderMaterial.new()
	mat.shader = BLADE
	st.set_material(mat)
	for i in 17:
		var angle := i*2.39996
		var axis := Vector3(cos(angle),0,sin(angle))
		var fan := Vector3(-axis.z,0,axis.x)
		var age := sqrt((i+.4)/17.)
		var length := (.43-.21*age+.068*sin(5.3*i))
		var foot := axis*.105*age
		var knee := foot+axis*(.018+.068*age)+Vector3.UP*length*.7
		var tip := foot+axis*(.038+.168*age)+Vector3.UP*length*(1.25-.56*age)
		var width := fan*(.009+.004*cos(5.7*i))
		var points := [foot-width,foot+width,knee-width*.69,knee+width*.69,tip]
		var shade := tint*(.84+.21*sin(angle*3.1))
		for j in [0,2,1,1,2,3,2,4,3]:
			var u: float = [0.,0.,.53,.53,1.][j]
			st.set_uv(Vector2(j%2,u))
			var color := shade*(.52+.61*u)
			color.a = 1.
			st.set_color(color)
			st.set_normal((axis+Vector3.UP*u).normalized())
			st.add_vertex(points[j])
	st.index()
	return st.commit()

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
