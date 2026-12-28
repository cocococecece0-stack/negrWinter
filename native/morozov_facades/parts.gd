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

func stamp(m: Kit, mobile: bool, name: String, at: Vector3, tint: Color, simple := false):
	if simple:
		# High sills keep their silhouette in both index sets. Do not pay
		# twice for their vertices or rebuild an unnecessary second mesh.
		var first := m.indices.size()
		_append(m,at,tint,arrays("mobile_far",name),false)
		if m.lod_error>0. and not m.fine_detail:
			m.distant.append_array(m.indices.slice(first))
		return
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

# V stays in the original UV frame on the imported pieces. The high bits
# carry the elevation normal and the visibility range. The finish stays
# independent, including on existing fixtures which move with the sill.
const ROOF_TILE := 16
const ZINC := 17
const SHUTTER := 18
const MULLION := 19
const SANDSTONE := 20
const SCREEN := 21
const CANOPY := 22
const STREET := 1
const SERVICE_PC := 2
const ROOF := 3

static func tag(m: Kit, start: int, range_id: int):
	var axis := m.pose.basis.z
	var face := 0 if axis.z>.5 else 1 if axis.x>.5 else 2 if axis.z<-.5 else 3
	var group := 9 if range_id==ROOF else 1+face+4*(range_id-1)
	for i in range(start,m.finishes.size()):
		var uv := m.finishes[i]
		uv.y += float(group)*16.
		m.finishes[i] = uv

# The mitred surround has one surface with three finish strips. Its wall
# backing is in the shell shader, so the entire profile can drop at LOD1.
func surround(m: Kit, centre: Vector3, colour: Color, stone: bool, scale := Vector3.ONE):
	if not sources.has("surround"):
		var model: Node = load("res://assets/morozov_winter/surround.glb").instantiate()
		var node := model as MeshInstance3D
		if not node: node = model.find_children("*","MeshInstance3D",true,false)[0]
		sources["surround"] = node.mesh.surface_get_arrays(0)
		model.free()
	var part: Array = sources["surround"]
	var vertices: PackedVector3Array = part[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = part[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = part[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = part[Mesh.ARRAY_INDEX]
	var first := m.vertices.size()
	var pose := m.pose.translated_local(centre)
	for i in vertices.size():
		var strip := floori(uv[i].x)
		var slot := SANDSTONE if stone else MULLION
		if strip==1: slot = Kit.METAL
		if strip==2: slot = SEAL
		m.vertices.append(pose*(vertices[i]*scale))
		m.normals.append(pose.basis*(normals[i]/scale).normalized())
		m.finishes.append(Vector2(slot,0.))
		m.colors.append(colour.lightened(.28) if strip==1 else colour)
	for index in indices: m.indices.append(first+index)
