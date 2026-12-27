extends "res://native/architecture_mesh.gd"
const INLAY := 8
const BRICK := 9

## Keep the original joinery at walking range. On the second index set,
## thin panels retain their two broad faces and long rods lose end caps.
## All six faces still exist in the close buffer. No duplicate vertices.
func box(p: Vector3, size: Vector3, color: Color, kind := STONE, rotation := Basis.IDENTITY):
	var first := indices.size()
	var near := fine_detail
	fine_detail = true
	super.box(p,size,color,kind,rotation)
	fine_detail = near
	if near or lod_error<=0.: return
	var longest := size.max_axis_index()
	var thinnest := size.min_axis_index()
	var breadth := size.x+size.y+size.z-size[thinnest]-size[longest]
	if breadth<.078 and kind!=LIGHT: return
	# Parent order is +/-Z, +/-X, +/-Y.
	if size[thinnest]<.17 and breadth>size[thinnest]*2.25:
		var begin := first+12*((thinnest+1)%3)
		distant.append_array(indices.slice(begin,begin+12))
	elif breadth<.35 and size[longest]>breadth*2.:
		var end := first+12*((longest+1)%3)
		distant.append_array(indices.slice(first,end))
		distant.append_array(indices.slice(end+12,first+36))
	else:
		distant.append_array(indices.slice(first,first+36))

func taper(base: Vector3, height: float, bottom: float, top: float, color: Color, kind := STONE, sides := 8):
	var first := vertices.size()
	var near := fine_detail
	fine_detail = true
	super.taper(base,height,bottom,top,color,kind,sides)
	fine_detail = near
	if near or lod_error<=0.: return
	var step := 2 if sides>=8 and sides%2==0 and maxf(bottom,top)<.55 else 1
	for j in range(0,sides,step):
		var a: int = first+j*4
		var b: int = a+(step-1)*4+2
		distant.append_array(PackedInt32Array([a,b,a+1,a,b+1,b]))

func bake(shadow_only := false) -> ArrayMesh:
	var mesh := super.bake(shadow_only)
	if not shadow_only:
		mesh.surface_set_material(0,load("res://native/xinhai_trim.tres"))
	return mesh
