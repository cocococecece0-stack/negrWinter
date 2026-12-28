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
	var leaf := ORMMaterial3D.new()
	leaf.albedo_texture = Maps.vram_plate(ROOT+"shrub_rgba.png")
	leaf.orm_texture = Maps.vram_plate(ROOT+"shrub_arm.jpg")
	leaf.ao_enabled = true
	leaf.normal_enabled = true
	leaf.normal_texture = Maps.vram_plate(ROOT+"shrub_nor_gl.jpg",true)
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf.alpha_scissor_threshold = .38
	leaf.backlight_enabled = true
	leaf.backlight = Color(.105,.155,.037)
	leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var group := preload("res://native/xinhai_lantern_hall.gd").batch(parent,label,mesh,leaf,poses,metres)
	group.lod_bias = .59
	return group
