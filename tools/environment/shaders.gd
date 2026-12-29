extends SceneTree
## Force material reflection even when a given benchmark camera culls the batch.
func _initialize():
	for target in ["native/morozov_paving","native/north/walk","native/xinhai_canal",
			"assets/noctis/night","assets/xinhai_world/loom","native/xinhai_rain",
			"native/aurelia_rain","native/environment/spray","native/environment/night_rain"]:
		var shader: Shader = load("res://"+target+".gdshader")
		var list := shader.get_shader_uniform_list()
		print(target," ",list.size())
		if list.is_empty() and not target.ends_with("/night_rain"):
			quit(1)
			return
	print("PASS shader reflection")
	quit()
