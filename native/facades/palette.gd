extends RefCounted
## Owned by the architectural kit for a single visit. The two array textures
## are shared by every plan. No global shader state or changes to other cities.
const ROOT := "res://assets/xinhai_facades/"
var walls := ShaderMaterial.new()
var joinery := ShaderMaterial.new()
var close := {}
var far := {}

static func _kit(profile: String) -> Dictionary:
	var root: Node = load(ROOT+"kit_"+profile+".glb").instantiate()
	var collection := {}
	for part in root.find_children("*","MeshInstance3D",true,false):
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var tags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i in tags.size():
			tags[i] = Vector2(roundf(tags[i].x*64.),8.+roundf(tags[i].y*8.))
		arrays[Mesh.ARRAY_TEX_UV2] = tags
		collection[String(part.name)] = arrays
	root.free()
	return collection

func setup(city):
	walls.shader = preload("res://native/facades/elevation.gdshader")
	joinery.shader = preload("res://native/facades/joinery.gdshader")
	var tier := "mobile" if city.Visual.mobile() else "pc"
	walls.set_shader_parameter("plate",load(ROOT+"colour_"+tier+".webp"))
	walls.set_shader_parameter("finish_map",load(ROOT+"surface_"+tier+".jpg"))
	walls.set_shader_parameter("rooms",load(ROOT+"windows.png"))
	for key in ["plate","finish_map","rooms"]:
		joinery.set_shader_parameter(key,walls.get_shader_parameter(key))
	joinery.set_shader_parameter("inlay",city.line.view.trim.get_shader_parameter("inlay"))
	joinery.set_shader_parameter("relief",load(ROOT+"lotus.png"))
	close = _kit(tier)
	far = _kit("mobile_far")
	city.line.sky.publish(city.scene.weather_environment.environment.sky.sky_material,true)
