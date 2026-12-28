extends ShaderMaterial
## Owned by the streamed SnowWalk mesh. The signal target is the material
## itself, so an unloaded tile leaves no bound callable retaining its plates.

func _init(body: Node3D, starter := false):
	shader = preload("res://native/north/walk.gdshader")
	set_shader_parameter("starter",starter)
	if starter:
		# The permanent walk must not pin M10's winter scans in every district.
		set_shader_parameter("snow",body.materials.snow.albedo_texture)
		set_shader_parameter("snow_n",body.materials.snow.normal_texture)
	else:
		var street = load("res://native/north/street.gd")
		for key in ["diff","nor_gl","arm"]:
			var suffix := "" if key=="diff" else ("_n" if key=="nor_gl" else "_arm")
			set_shader_parameter("snow"+suffix,street._plate("res://assets/north/snow_02_%s.jpg"%key))
	preload("res://native/morozov_surface_detail.gd").winter_ground(self,true)
	var weather = body.get_parent().get_node("Weather") if starter else body.get_parent().scene.get_node("Weather")
	weather.weather_changed.connect(_on_weather)
	_on_weather(weather.mode)

func _on_weather(mode: int):
	set_shader_parameter("accumulation",[.36,.53,.94][mode])
