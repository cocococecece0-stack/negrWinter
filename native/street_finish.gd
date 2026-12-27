extends RefCounted
## The three maps of a scan always travel together. Only load them for the
## current city. ResourceLoader shares them with any close-up props in view.
const ROOT := "res://assets/streets/"
const Surface = preload("res://native/morozov_surface_detail.gd")

static func bind(mat: ShaderMaterial, slot: String, id: String, resolution := "1k") -> void:
	var prefix := ROOT+id+"_"
	var ext := "_"+resolution+".jpg"
	mat.set_shader_parameter(slot,Surface.vram_plate(prefix+"diff"+ext) if id else null)
	mat.set_shader_parameter(slot+"_n",Surface.vram_plate(prefix+"nor_gl"+ext,true) if id else null)
	mat.set_shader_parameter(slot+"_arm",Surface.vram_plate(prefix+"arm"+ext,false,true) if id else null)

static func plaster(mat: ShaderMaterial, slot: String) -> void:
	mat.set_shader_parameter(slot,preload("res://assets/grey_plaster_diff_1k.jpg"))
	mat.set_shader_parameter(slot+"_n",preload("res://assets/grey_plaster_nor_gl_1k.jpg"))
	mat.set_shader_parameter(slot+"_arm",preload("res://assets/architecture/grey_plaster_arm_1k.jpg"))
