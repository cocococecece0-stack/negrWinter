extends RefCounted
## Continuous strips, not independent line caps. Preserve changes of span
## classification even at the coarsest sample spacing.
const Geo=preload("../country/geo.gd")

static func mesh() -> ArrayMesh:
	var points:=PackedVector3Array()
	var side:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var ink:=PackedColorArray()
	var faces:=PackedInt32Array()
	for j in Geo.tracks.size():
		var lane:=Geo.tracks[j]
		var span:=Geo.bridges[j]
		var metres:=0.
		for i in lane.size():
			if i: metres+=lane[i].distance_to(lane[i-1])
			if i%4 and i<lane.size()-1 and span[i]==span[i-1] and span[i]==span[i+1]: continue
			var along:=lane[mini(i+1,lane.size()-1)]-lane[maxi(0,i-1)]
			var across:=Vector3.UP.cross(along).normalized()
			var v:=points.size()
			for edge in [-1.,1.]:
				points.append(lane[i])
				side.append(across)
				uv.append(Vector2(edge,metres))
				ink.append(Color(1. if j>=11 else (.5 if j>=6 else 0.),float(span[i]),Geo.widths[j]/32.))
			if i: faces.append_array(PackedInt32Array([v-2,v-1,v,v-1,v+1,v]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=side
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_COLOR]=ink
	arrays[Mesh.ARRAY_INDEX]=faces
	var strips:=ArrayMesh.new()
	strips.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return strips
