extends RefCounted
## Owned by the architectural kit for a single visit. The two array textures
## are shared by every plan. No global shader state or changes to other cities.
const ROOT := "res://assets/xinhai_facades/"
var walls := ShaderMaterial.new()

func setup(city):
	walls.shader = preload("res://native/facades/elevation.gdshader")
	var tier := "mobile" if city.Visual.mobile() else "pc"
	walls.set_shader_parameter("plate",load(ROOT+"colour_"+tier+".webp"))
	walls.set_shader_parameter("finish_map",load(ROOT+"surface_"+tier+".jpg"))
	walls.set_shader_parameter("rooms",city.line.view.trim.get_shader_parameter("rooms"))
	# Copy only after the existing sky controller has set its time and weather.
	# A same-city transfer can recreate that controller in a different order.
	city.scene.get_node("Weather").weather_changed.connect(_sky.bind(city),CONNECT_DEFERRED)
	_sky(0,city)

func _sky(_mode: int, city):
	if not is_instance_valid(city) or not city.xinhai or not city.line: return
	var trim: ShaderMaterial = city.line.view.trim
	for key in ["night","rain","horizon","zenith"]:
		walls.set_shader_parameter(key,trim.get_shader_parameter(key))
