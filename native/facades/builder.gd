extends "res://native/xinhai_joinery.gd"
## Append the authored profiles to the SAME surface as the generated walls.
## GLB UV0 is metric (normalised for the medallion), UV1 labels the finish.
## In the combined kit UV holds finish/room metadata, UV2 carries the unwrap.
const CERAMIC_ROOF := 27
const PORCELAIN := 28
const RENDER := 29
const LOTUS := 30
const BRONZE := 31
var fittings := []
var charts := []

func fit(key: String, at: Vector3):
	fittings.append([key,pose*at])

func _append(part: Array, origin: Vector3, far: bool, metric: PackedVector2Array, tangents: PackedFloat32Array):
	var start := vertices.size()
	vertices.append_array(Transform3D(Basis.IDENTITY,origin)*part[Mesh.ARRAY_VERTEX])
	normals.append_array(part[Mesh.ARRAY_NORMAL])
	colors.append_array(part[Mesh.ARRAY_COLOR])
	finishes.append_array(part[Mesh.ARRAY_TEX_UV2])
	metric.append_array(part[Mesh.ARRAY_TEX_UV])
	tangents.append_array(part[Mesh.ARRAY_TANGENT])
	var added: PackedInt32Array = part[Mesh.ARRAY_INDEX].duplicate()
	for i in added.size(): added[i] += start
	if far:
		distant.append_array(added)
	else:
		indices.append_array(added)

func exterior(palette) -> ArrayMesh:
	if fittings.is_empty() and charts.is_empty():
		var plain := bake()
		plain.surface_set_material(0,palette.joinery)
		return plain
	assert(lod_error>0.)
	var metric := PackedVector2Array()
	var tangents := PackedFloat32Array()
	metric.resize(vertices.size())
	tangents.resize(vertices.size()*4)
	# Generated faces project in metres in the vertex shader, including any
	# vertical stretch. Their tangent attribute is unused, but must be valid.
	for i in vertices.size():
		tangents[4*i] = 1.
		tangents[4*i+3] = 1.
	for chart in charts:
		var tangent: Vector3 = chart[2]
		for i in 4:
			var index: int = chart[0]+i
			metric[index] = chart[1][i]
			tangents[4*index] = tangent.x
			tangents[4*index+1] = tangent.y
			tangents[4*index+2] = tangent.z
			tangents[4*index+3] = chart[3]
	for pair in fittings:
		_append(palette.close[pair[0]],pair[1],false,metric,tangents)
		_append(palette.far[pair[0]],pair[1],true,metric,tangents)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = tangents
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = finishes
	data[Mesh.ARRAY_TEX_UV2] = metric
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{lod_error:distant})
	mesh.surface_set_material(0,palette.joinery)
	return mesh

func window(at: Vector3, w: float, h: float, id: int):
	var base := finishes.size()
	var right := Vector3.RIGHT*w*.5
	var up := Vector3.UP*h
	face(at-right,at+right,at+right+up,at-right+up,Color("384647"),11+posmod(id,16))
	for k in 4:
		finishes[base+k].y = [2.,3.,1.,0.][k]

func strip_course(start: float, end: float, y: float, back: float, profile: Array, tint: Color, kind: int):
	# Trace a sill section from the underside out and back across the cap.
	for i in profile.size()-1:
		var a := Vector3(start,y+profile[i].y,back+profile[i].x)
		var d := Vector3(start,y+profile[i+1].y,back+profile[i+1].x)
		var width := Vector3.RIGHT*(end-start)
		face(a,a+width,d+width,d,tint,kind)

func medallion(at: Vector3, size: float):
	var half := Vector3.RIGHT*size*.5
	var up := Vector3.UP*size*.5
	var start := finishes.size()
	face(at-half-up,at+half-up,at+half+up,at-half+up,Color("59281c"),LOTUS)
	for i in 4: finishes[start+i].y = [2.,3.,1.,0.][i]

func tiled(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, uv: PackedVector2Array, kind := CERAMIC_ROOF):
	# Preserve authored metre distances over a curved or pitched course.
	# Projection per face would reset the eave texture at every bend.
	var start := vertices.size()
	var u := uv[1]-uv[0]
	var v := uv[2]-uv[0]
	var det := u.cross(v)
	assert(absf(det)>.00001)
	var tangent := (pose.basis*((b-a)*v.y-(c-a)*u.y)/det).normalized()
	face(a,b,c,d,tint.srgb_to_linear(),kind)
	for i in 4: finishes[start+i].y = 11.
	charts.append([start,uv,tangent,-signf(det)])
