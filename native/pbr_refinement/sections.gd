extends RefCounted
## Use the same texture objects as the resident street and shell materials.
## The canal is the only city with a new atlas. No cross-city static cache.
const Plates = preload("res://native/morozov_surface_detail.gd")
const DISTRICTS := ["morozov","aurelia","xinhai","noctis"]

static func bind(material: ShaderMaterial, city: String):
	var index := DISTRICTS.find(city)
	assert(index>=0)
	material.set_shader_parameter("district",index)
	for i in 3:
		var channel: String = ["diff","nor_gl","arm"][i]
		var key: String = ["finish_base","finish_normal","finish_orm"][i]
		var tex: Texture2D
		match index:
			0:
				tex = Plates.vram_plate("res://assets/streets/snow_01_"+channel+"_1k.jpg",i==1,i==2)
			1:
				var prefix := "architecture/" if i==2 else ""
				tex = load("res://assets/"+prefix+"blue_metal_plate_"+channel+"_1k.jpg")
			2:
				tex = load("res://assets/pbr_refinement/river_"+channel+".jpg")
			3:
				tex = Plates.vram_plate("res://assets/noctis/guild_"+channel+".jpg",i==1)
		material.set_shader_parameter(key,tex)
