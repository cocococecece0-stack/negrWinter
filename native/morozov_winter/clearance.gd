extends RefCounted
## Shared room centres and footprint, in the M10 street frame. Include the
## outside 125 mm of the side walls, and room for loaded, moving boughs.
const SITES := [Vector3(-15,0,-4),Vector3(-15,0,5),Vector3(15,0,-4),Vector3(15,0,5)]
const HALF := Vector2(4.125,3.625)
const GUARD := .68
const PIT_EDGE := 7.74 # 1.64 m beyond the line of bollards

# Max radial support of real imported vertices across both LODs, once per
# variant. The inflated rotated AABB would force all firs into the road.
static func canopy(meshes: Array) -> float:
	var r2 := 0.
	for mesh: Mesh in meshes:
		for index in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]:
				r2 = maxf(r2,v.x*v.x+v.z*v.z)
	return sqrt(r2)

static func placement(side: int, i: int, radius: float) -> Transform3D:
	var s := .51 + float((i*7+side+4)%5)*.041
	var along := -17.5+i*5.
	var lateral := 9.95 if i in [2,3,4,5] else 12.4
	var width := radius*s
	for room: Vector3 in SITES:
		if side*room.x<0. or absf(room.z-along)>HALF.y+width+GUARD: continue
		var wall := absf(room.x)-HALF.x-GUARD
		# Prefer a root shift on the existing snow verge. If the crown is
		# too wide, select a slimmer habit, preserving height and yaw.
		lateral = maxf(PIT_EDGE,minf(lateral,wall-width))
		width = minf(width,wall-lateral)
	var axis := Basis(Vector3.UP,(i*3+side)*.89)
	return Transform3D(axis.scaled_local(Vector3(width/radius,s,width/radius)),Vector3(side*lateral,-.12,along))
