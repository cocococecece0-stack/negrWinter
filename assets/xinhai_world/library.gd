extends Node
## One library per Xinhai visit. Models share imported meshes, textures and
## a single opaque material. Streamed fixtures belong to their original rooms.
const ROOT := "res://assets/xinhai_world/"
const Surface = preload("res://native/morozov_surface_detail.gd")
const Ateliers = preload("res://native/xinhai_ateliers.gd")
var mobile := false
var finish: ShaderMaterial
var glass: ShaderMaterial
var stock := {}
var _cell := Vector2i(-999,-999)
var _sky := -1
var market := preload("res://native/facades/market.gd").new()

func setup(line: Node):
	name = "WorldAssets"
	line.add_child(self)
	mobile = line.city.Visual.mobile()
	var resolution := "1024" if mobile else "2048"
	# F2 can replace the line while leaving adjacent cells intact. Load the
	# same resource as those retained cells and release it on the last exit.
	finish = load(ROOT+"loom.tres")
	glass = load(ROOT+"glass.tres")
	var ids := {"pigment":"base","weave":"normal","packed_orm":"orm"}
	for key in ids:
		var path: String = ROOT+"loom_"+ids[key]+"_"+resolution+".jpg"
		finish.set_shader_parameter(key,Surface.vram_plate(path,key=="weave"))

func _process(_dt: float):
	var line = get_parent()
	if line.sky.mode!=_sky:
		_sky = line.sky.mode
		finish.set_shader_parameter("night",_sky==1)
		for key in ["horizon","zenith"]:
			for panel in [finish,glass]:
				panel.set_shader_parameter(key,line.view.trim.get_shader_parameter(key))
	var camera := get_viewport().get_camera_3d()
	if camera: market.follow(self,line,camera.global_position,_cell!=line.city.center)
	if _cell==line.city.center: return
	_cell = line.city.center
	# The cell builder creates its ArrayMesh before the port is attached.
	# Bind child batches once, after streaming, including a return from F2.
	for cell in line.city.tiles.values():
		var port = cell.get_node_or_null("Port")
		if port and not port.has_meta("world_assets"):
			Ateliers.mount(self,port)
			port.set_meta("world_assets",true)

func mesh_for(family: String, part: String, distant: bool) -> Mesh:
	var profile := "mobile_far" if distant else ("mobile" if mobile else "pc")
	var id := family+"_"+profile
	if not stock.has(id):
		var scene := (load(ROOT+id+".glb") as PackedScene).instantiate()
		var source := {}
		for node in scene.find_children("*","MeshInstance3D",true,false):
			source[node.name] = node.mesh
		stock[id] = source
		scene.free()
	return stock[id][part]

func _batch(parent: Node3D, mesh: Mesh, label: String, poses: Array[Transform3D],
		tones: Array[Color], limit: float, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not tones.is_empty()
	mm.mesh = mesh
	mm.instance_count = poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
		if mm.use_custom_data: mm.set_instance_custom_data(i,tones[i%tones.size()])
	var item := MultiMeshInstance3D.new()
	item.name = label
	item.multimesh = mm
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.visibility_range_end = limit
	item.visibility_range_end_margin = minf(1.5,limit*.09)
	parent.add_child(item)
	return item

func place(parent: Node3D, family: String, part: String, label: String, poses: Array[Transform3D],
		tones: Array[Color], change: float, limit: float, surface: Material = null) -> MultiMeshInstance3D:
	# Parent becomes the silhouette at distance. One visibility dependency
	# prevents a gap or double draw inside the hysteresis band.
	if not surface: surface = finish
	var low := _batch(parent,mesh_for(family,part,true),label,poses,tones,limit,surface)
	low.visibility_range_begin = change if mobile else change*1.45
	low.visibility_range_begin_margin = minf(.8,change*.09)
	var high := _batch(low,mesh_for(family,part,false),"Near",poses,tones,0.,surface)
	high.visibility_parent = NodePath("..")
	if part=="Pendant":
		# Negative alpha reserves the knot tag on these opaque instances only.
		for i in poses.size():
			var tone := tones[i%tones.size()]
			tone.a = -1.
			low.multimesh.set_instance_custom_data(i,tone)
			high.multimesh.set_instance_custom_data(i,tone)
		preload("res://native/environment/props.gd").bind(high,part,poses,low.multimesh)
	low.lod_bias = .66 if mobile else 1.
	return low

# A few original visual blocks share a draw with their room or carriage.
# Remove complete records, preserving every other transform, colour and finish.
# Match the whole set before writing. Never change a collider or a shared mesh.
func remove_boxes(parent: Node3D, expected: Array[Transform3D]) -> bool:
	var city = get_parent().city
	for node in parent.get_children():
		if not node is MultiMeshInstance3D or node.material_override!=city.basic: continue
		var mm: MultiMesh = node.multimesh
		if mm.mesh!=city.cube or not mm.use_colors or not mm.use_custom_data: continue
		var pending := expected.duplicate()
		var remove := PackedInt32Array()
		for i in mm.instance_count:
			var pose := mm.get_instance_transform(i)
			for j in pending.size():
				if pose.is_equal_approx(pending[j]):
					pending.remove_at(j)
					remove.append(i)
					break
		if remove.size()!=expected.size(): continue
		# Godot Transform3D (12), instance colour (4), custom data (4).
		var raw := mm.buffer
		if raw.size()!=20*mm.instance_count: continue
		var smaller := PackedFloat32Array()
		var start := 0
		for i in remove:
			smaller.append_array(raw.slice(start,20*i))
			start = 20*(i+1)
		smaller.append_array(raw.slice(start))
		mm.instance_count -= remove.size()
		mm.buffer = smaller
		return true
	# The headless dummy renderer has no instance transforms. Keep the
	# original batch if a renderer or a future layout cannot be identified.
	return false
