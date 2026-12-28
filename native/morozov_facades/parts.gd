extends RefCounted
## Snap Blender modules to an ArchitectureMesh in local metres. Near and far
## share the same opaque draw, even when their profiles have different topology.
const Kit = preload("res://native/architecture_mesh.gd")
const ROOT := "res://assets/morozov/facades/parts/"
const CASING := 11
const WOOD := 12
const STEEL := 13
const SEAL := 14
const DECK := 15
var sources := {}

func arrays(profile: String, name: String) -> Array:
	var key := profile+"_"+name
	if not sources.has(key):
		var mesh := load(ROOT+key+".obj") as Mesh
		assert(mesh and mesh.get_surface_count()==1)
		sources[key] = mesh.surface_get_arrays(0)
	return sources[key]

func stamp(m: Kit, mobile: bool, name: String, at: Vector3, tint: Color):
	var close := arrays("mobile" if mobile else "pc",name)
	_append(m,at,tint,close,false)
	if m.lod_error>0. and not m.fine_detail:
		_append(m,at,tint,arrays("mobile_far",name),true)

func _append(m: Kit, at: Vector3, tint: Color, part: Array, far: bool):
	var vertices: PackedVector3Array = part[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = part[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = part[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = part[Mesh.ARRAY_INDEX]
	var first := m.vertices.size()
	var pose := m.pose.translated_local(at)
	for i in vertices.size():
		m.vertices.append(pose*vertices[i])
		m.normals.append(pose.basis*normals[i])
		m.finishes.append(uv[i])
		m.colors.append(tint)
	if far:
		for index in indices: m.distant.append(first+index)
	else:
		for index in indices: m.indices.append(first+index)
