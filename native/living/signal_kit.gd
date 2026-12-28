extends RefCounted
## Share the same hardware on four arms and leave all 16 signal lenses with Flow.
var batches: Array[MultiMesh] = []
var metal := ShaderMaterial.new()

func _init():
	metal.shader = preload("res://native/living/signal.gdshader")
	metal.set_shader_parameter("alloy",load("res://assets/blue_metal_plate_diff_1k.jpg"))
	metal.set_shader_parameter("normal_gl",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	metal.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	var mobile := preload("res://native/morozov_visual_profile.gd").mobile()
	for profile in (["mobile","mobile_far"] if mobile else ["pc","mobile","mobile_far"]):
		var scene: Node = load("res://assets/living/signals_"+profile+".glb").instantiate()
		var model := scene as MeshInstance3D
		if not model: model = scene.find_children("*","MeshInstance3D",true,false)[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = model.mesh
		scene.free()
		mm.instance_count = 4
		for i in 4: mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,i*PI*.5),Vector3.ZERO))
		batches.append(mm)

func install(node: Node3D):
	var start := 0.
	for i in batches.size():
		var hardware := MultiMeshInstance3D.new()
		hardware.name = "SignalLOD%d"%i
		hardware.multimesh = batches[i]
		hardware.material_override = metal
		hardware.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hardware.visibility_range_begin = start
		start = [23.,55.,146.][3-batches.size()+i]
		hardware.visibility_range_end = start
		node.add_child(hardware)
