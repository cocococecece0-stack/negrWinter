extends RefCounted
## Indexed, flat-shaded joinery. All finishes share one opaque draw surface.
## Dimensions are metres. Faces are listed counterclockwise from the outside.
enum { STONE, METAL, GLASS, LIGHT, SNOW, PAINT, OXIDE, ASH, PARQUET, TILE, CLOTH }
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var finishes := PackedVector2Array()
var indices := PackedInt32Array()
# Optional index-only mesh LOD. Keep the same vertices, UVs and draw surface.
var lod_error := 0.
var fine_detail := false
var distant := PackedInt32Array()
var pose := Transform3D.IDENTITY

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind: int):
	var start := vertices.size()
	var normal := (pose.basis * (b-a).cross(c-a)).normalized()
	for p in [a,b,c,d]:
		vertices.append(pose*p)
		normals.append(normal)
		colors.append(color)
		finishes.append(Vector2(kind,0))
	var face_indices := PackedInt32Array([start,start+2,start+1,start,start+3,start+2])
	indices.append_array(face_indices)
	if lod_error>0. and not fine_detail: distant.append_array(face_indices)

func strip(a: Vector3, b: Vector3, width: float, normal: Vector3, color: Color, kind := METAL):
	var edge := (b-a).cross(normal).normalized()*(.5*width)
	face(a-edge,a+edge,b+edge,b-edge,color,kind)

# Upright between two courses on a solid backing. Only three sides show.
func jamb(p: Vector3, size: Vector3, color: Color, kind := STONE):
	var x := Vector3.RIGHT*size.x*.5
	var y := Vector3.UP*size.y*.5
	var z := Vector3.BACK*size.z*.5
	face(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,color,kind)
	face(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,color,kind)
	face(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,color,kind)

# Tessellate the built-in font once per facade, not one transparent Label3D
# per sign. Its strokes join the close index buffer of the existing surface.
func lettering(caption: String, center: Vector3, width: float, height: float, color: Color, kind := LIGHT):
	var letters := TextMesh.new()
	letters.depth = 0.
	letters.font_size = 48
	letters.pixel_size = .01
	letters.curve_step = 2.25
	letters.text = caption
	var data := letters.get_mesh_arrays()
	var bounds := letters.get_aabb()
	if bounds.size.x<=0. or bounds.size.y<=0.: return
	var size := minf(width/bounds.size.x,height/bounds.size.y)
	var start := vertices.size()
	for p in data[Mesh.ARRAY_VERTEX]:
		vertices.append(pose*(center+(p-bounds.get_center())*size))
		normals.append(pose.basis.z)
		colors.append(color)
		finishes.append(Vector2(kind,0))
	for index in data[Mesh.ARRAY_INDEX]:
		indices.append(start+index)

func box(p: Vector3, size: Vector3, color: Color, kind := STONE, rotation := Basis.IDENTITY):
	var x := rotation.x*size.x*.5
	var y := rotation.y*size.y*.5
	var z := rotation.z*size.z*.5
	face(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,color,kind)
	face(p+x-y-z,p-x-y-z,p-x+y-z,p+x+y-z,color,kind)
	face(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,color,kind)
	face(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,color,kind)
	face(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,color,kind)
	face(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,color,kind)

func beam(a: Vector3, b: Vector3, width: float, depth: float, color: Color, kind := METAL):
	var axis := (b-a).normalized()
	var across := axis.cross(Vector3.BACK if absf(axis.z)<.99 else Vector3.UP).normalized()
	box((a+b)*.5,Vector3(width,a.distance_to(b),depth),color,kind,Basis(across,axis,across.cross(axis)))

# Open at the ends, meeting plinths, caps or adjacent courses.
func taper(base: Vector3, height: float, bottom: float, top: float, color: Color, kind := STONE, sides := 8):
	for i in sides:
		var angle := (i+.5)*TAU/sides
		var next := angle+TAU/sides
		var a := Vector3(cos(angle),0,sin(angle))
		var b := Vector3(cos(next),0,sin(next))
		var cap := base+Vector3.UP*height
		face(base+a*bottom,cap+a*top,cap+b*top,base+b*bottom,color,kind)

func bake(shadow_only := false) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	if not shadow_only:
		data[Mesh.ARRAY_NORMAL] = normals
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_TEX_UV] = finishes
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	var levels := {}
	if not distant.is_empty() and distant.size()<indices.size():
		levels[lod_error] = distant
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],levels)
	if not shadow_only:
		mesh.surface_set_material(0,preload("res://native/architecture_trim.tres"))
	return mesh

static func place(parent: Node3D, mesh: Mesh, label: String, end: float, silhouette: Mesh = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.visibility_range_end = end
	node.visibility_range_end_margin = 5.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if silhouette:
		# Let eaves, spires and arches cast shadows without repeating the
		# mouldings, individual tiles and lamps in every directional cascade.
		var proxy := MeshInstance3D.new()
		proxy.name = "Silhouette"
		proxy.mesh = silhouette
		proxy.visibility_range_end = end
		proxy.visibility_range_end_margin = 5.
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.add_child(proxy)
	parent.add_child(node)
	return node
