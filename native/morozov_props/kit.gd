extends RefCounted
## Text meshes compiled from the exact three Blender exports. No resources
## belonging to other cities or imported scans are mutated.
const Visual = preload("res://native/morozov_visual_profile.gd")
const ROOT := "res://assets/morozov_props/"
const ENAMELS := ["417478","28544e","ac552d","266080","628777","405878","be6334","bb4736"]
static var finishes := {}

static func mesh(model: String, far := false) -> ArrayMesh:
	var profile := "mobile_far" if far else "mobile" if Visual.mobile() else "pc"
	return load(ROOT+profile+"/"+model+".obj") as ArrayMesh

static func finish(district: int) -> ShaderMaterial:
	# Hold only weak references between visits. Instances keep their own
	# material alive for the lifetime of the tile or lamp batch.
	if finishes.has(district):
		var cached: ShaderMaterial = finishes[district].get_ref()
		if cached: return cached
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/morozov_props/surface.gdshader")
	mat.set_shader_parameter("enamel",Color(ENAMELS[district]))
	mat.set_shader_parameter("plate",preload("res://assets/blue_metal_plate_diff_1k.jpg"))
	mat.set_shader_parameter("plate_normal",preload("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	mat.set_shader_parameter("plate_arm",preload("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	finishes[district] = weakref(mat)
	return mat

static func batch(parent: Node3D, model: String, district: int, far: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(model,far)
	var node := MultiMeshInstance3D.new()
	node.name = "%s_%d_%s" % [model,district,"Far" if far else "Near"]
	node.multimesh = mm
	node.material_override = finish(district)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func fill(node: MultiMeshInstance3D, poses: Array) -> void:
	var mm := node.multimesh
	if mm.instance_count<poses.size():
		mm.instance_count = poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
	mm.visible_instance_count = poses.size()
	node.visible = not poses.is_empty()
