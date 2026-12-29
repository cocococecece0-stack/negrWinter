extends RefCounted
## The last streamed batch owns the plates and meshes. Never pin a departed city.
const Maps = preload("res://native/morozov_surface_detail.gd")
const Visual = preload("res://native/morozov_visual_profile.gd")
static var sheets := {}

static func _material(sheet: String) -> ShaderMaterial:
	var material: ShaderMaterial
	if sheets.has(sheet):
		material = sheets[sheet].get_ref()
	if material: return material
	var path := "res://assets/streetside/"+sheet
	material = ShaderMaterial.new()
	if sheet=="guild":
		material.shader = preload("res://assets/noctis/cargo.gdshader")
		var hall = load("res://assets/noctis/finish.gd").material()
		for param in ["irradiance","guilds"]:
			material.set_shader_parameter(param,hall.get_shader_parameter(param))
	else:
		material.shader = preload("res://native/streetside/patina.gdshader")
	for channel in ["diff","nor_gl","arm"]:
		material.set_shader_parameter(channel,Maps.vram_plate(path+"_"+channel+".jpg",channel=="nor_gl"))
	if sheet=="winter": material.set_shader_parameter("splash",.84)
	var scene: Node = load(path+".glb").instantiate()
	for part in scene.find_children("*","MeshInstance3D",true,false):
		material.set_meta(part.name,part.mesh)
	scene.free()
	sheets[sheet] = weakref(material)
	return material

static func at(p: Vector3, yaw := 0., factor := 1.) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),p)

static func zone(parent: Node3D, label: String, pose := Transform3D.IDENTITY) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.transform = pose
	node.set_meta("streetside",true)
	parent.add_child(node)
	return node

static func put(parent: Node3D, sheet: String, model: String, poses: Array, limit := 33.):
	if poses.is_empty(): return
	var finish := _material(sheet)
	var bounds: AABB
	var quality := 1. if Visual.mobile() else 1.45
	var split := 11. * quality
	var close: MultiMeshInstance3D
	var distant: MultiMesh
	for level in (2 if limit>16. else 1):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = finish.get_meta(model+("Far" if level else ""))
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i,poses[i])
			var box: AABB = poses[i]*batch.mesh.get_aabb()
			if level==0: bounds = box if i==0 else bounds.merge(box)
		# A matching centre keeps distance selection identical across the LOD pair.
		batch.custom_aabb = bounds.grow(.02)
		var node := MultiMeshInstance3D.new()
		node.name = model+str(level)
		node.multimesh = batch
		node.material_override = finish
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_begin = split if level else 0.
		node.visibility_range_end = split if level==0 and limit>16. else limit*quality
		parent.add_child(node)
		if level: distant = batch
		else: close = node
	preload("res://native/environment/props.gd").bind(close,model,poses,distant)
