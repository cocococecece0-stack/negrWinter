extends RefCounted
## Real-scale CC0 meshes. Preserve the imported LODs, UVs and pivot.
const ROOT := "res://assets/streets/"
const Surface = preload("res://native/morozov_surface_detail.gd")

static func finish_for(id: String) -> ORMMaterial3D:
	var finish := ORMMaterial3D.new()
	finish.albedo_texture = Surface.vram_plate(ROOT+id+"_diff_1k.jpg")
	finish.normal_enabled = true
	finish.normal_texture = Surface.vram_plate(ROOT+id+"_nor_gl_1k.jpg",true)
	finish.orm_texture = Surface.vram_plate(ROOT+id+"_arm_1k.jpg")
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return finish

static func mount(parent: Node3D, id: String, p: Vector3, distance_m: float, factor := 1., yaw := 0., active := true) -> Node3D:
	var scene := load(ROOT+id+".glb") as PackedScene
	var model := scene.instantiate() as Node3D
	model.visible = active
	var finish := finish_for(id) if active else null
	var parts := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D: parts.append(model)
	for part in parts:
		part.material_override = finish
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = distance_m
		part.visibility_range_end_margin = 1.
	model.name = id
	model.set_meta("street_asset",id)
	model.transform = Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),p)
	parent.add_child(model)
	return model

# Retain the interactive hinge and its pose, release the larger texture sets.
static func resident(model: Node3D, enabled: bool) -> void:
	var finish := finish_for(model.get_meta("street_asset")) if enabled else null
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.material_override = finish
	if model is MeshInstance3D: model.material_override = finish
	model.visible = enabled
