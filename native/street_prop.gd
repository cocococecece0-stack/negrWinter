extends RefCounted
## Real-scale CC0 meshes. Keep importer-generated LODs and the original UVs.
## Materials belong to the placed object. No edits to shared imported meshes.
const ROOT := "res://assets/streets/"

static func mount(parent: Node3D, id: String, p: Vector3, distance_m: float, factor := 1., yaw := 0.) -> Node3D:
	var scene := load(ROOT+id+".glb") as PackedScene
	var model := scene.instantiate() as Node3D
	var finish := ORMMaterial3D.new()
	finish.albedo_texture = load(ROOT+id+"_diff_1k.jpg")
	finish.normal_enabled = true
	finish.normal_texture = load(ROOT+id+"_nor_gl_1k.jpg")
	finish.orm_texture = load(ROOT+id+"_arm_1k.jpg")
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var parts := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D: parts.append(model)
	for part in parts:
		part.material_override = finish
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = distance_m
		part.visibility_range_end_margin = 1.
	model.name = id
	model.transform = Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),p)
	parent.add_child(model)
	return model
