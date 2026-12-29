extends RefCounted
const Finish = preload("res://assets/noctis/finish.gd")
const Visual = preload("res://native/morozov_visual_profile.gd")

# Mesh references live as long as this visit's material. Imported meshes
# retain the blank glTF material. The shared PBR override belongs to the node.
static func mesh(part: String, far: bool, family: String) -> Mesh:
	var id := family+"_"+("mobile_far" if far else ("mobile" if Visual.mobile() else "pc"))
	var cache := Finish.material()
	if not cache.has_meta(id):
		var source := (load(Finish.ROOT+id+".glb") as PackedScene).instantiate()
		var meshes := {}
		for node in source.find_children("*","MeshInstance3D",true,false):
			meshes[node.name] = node.mesh
		cache.set_meta(id,meshes)
		source.free()
	return cache.get_meta(id)[part]

static func _group(parent: Node3D, part: String, label: String, poses: Array[Transform3D],
		far: bool, family: String, finish: Material) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh(part,far,family)
	batch.instance_count = poses.size()
	for i in poses.size(): batch.set_instance_transform(i,poses[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.material_override = finish
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func place(parent: Node3D, part: String, label: String, poses: Array[Transform3D],
		change: float, end: float, family := "ironwork", finish: Material = null) -> MultiMeshInstance3D:
	if not finish: finish = Finish.material()
	var low := _group(parent,part,label,poses,true,family,finish)
	low.visibility_range_begin = change if Visual.mobile() else change*1.6
	low.visibility_range_begin_margin = 1.3
	low.visibility_range_end = end
	low.visibility_range_end_margin = 2.
	var high := _group(low,part,"Near",poses,false,family,finish)
	high.visibility_parent = NodePath("..")
	preload("res://native/environment/props.gd").bind(high,part,poses,low.multimesh)
	return low

# One material for eight chart regions. Keep the LOD bounds local to the room.
static func furnish(parent: Node3D, id: String, poses: Array[Transform3D], near := 13., end := 38.):
	if poses.is_empty(): return
	place(parent,"PR_"+id,id,poses,near,end,"atelier",Finish.stock("atelier"))
