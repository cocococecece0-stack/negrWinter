extends RefCounted
## The GLB keeps only geometry and the original island UVs. The projected
## bounds of the unscaled specimen are 1.05–1.27 m across and 1.23 m high.
const ROOT := "res://assets/two_city_v5/"
const Maps = preload("res://native/morozov_surface_detail.gd")

static func place(parent: Node3D, label: String, poses: Array[Transform3D], metres: float):
	var source := (load(ROOT+"shrub.glb") as PackedScene).instantiate()
	var part: MeshInstance3D = source if source is MeshInstance3D else source.find_children("*","MeshInstance3D",true,false)[0]
	var mesh := part.mesh
	source.free()
	var leaf := ShaderMaterial.new()
	leaf.shader = preload("res://native/vegetation/myrtle.gdshader")
	leaf.set_shader_parameter("leaves",Maps.vram_plate(ROOT+"shrub_rgba.png"))
	leaf.set_shader_parameter("surface",Maps.vram_plate(ROOT+"shrub_arm.jpg"))
	leaf.set_shader_parameter("relief",Maps.vram_plate(ROOT+"shrub_nor_gl.jpg",true))
	var group := preload("res://native/xinhai_lantern_hall.gd").batch(parent,label,mesh,leaf,poses,metres)
	group.lod_bias = .59
	group.extra_cull_margin = .49
	return group
