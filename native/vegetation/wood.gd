extends RefCounted

static func bark(winter := false, sapling := false) -> ShaderMaterial:
	var bark_mat := ShaderMaterial.new()
	bark_mat.shader = preload("res://native/vegetation/bark.gdshader")
	bark_mat.set_shader_parameter("wood",load("res://assets/environment/bark.jpg"))
	bark_mat.set_shader_parameter("relief",load("res://assets/environment/bark_normal.jpg"))
	bark_mat.set_shader_parameter("arm",load("res://assets/pbr_library/bark_arm_1k.jpg"))
	bark_mat.set_shader_parameter("winter",winter)
	bark_mat.set_shader_parameter("sapling",sapling)
	return bark_mat

static func bare() -> ArrayMesh:
	# Reuse only the authored, UV-unwrapped wood forks, not summer leaves.
	var tree := (load("res://assets/environment/broadleaf_1_far.glb") as PackedScene).instantiate()
	var part: MeshInstance3D = tree if tree is MeshInstance3D else tree.find_children("*","MeshInstance3D",true,false)[0]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part.mesh.surface_get_arrays(0))
	tree.free()
	mesh.surface_set_material(0,bark(true,true))
	return mesh
