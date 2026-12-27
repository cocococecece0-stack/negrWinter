extends SceneTree
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Preview requires a graphics display")
		quit(1)
		return
	var scene := Node3D.new()
	root.add_child(scene)
	var asset = load("res://mobile.glb").instantiate()
	scene.add_child(asset)
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#394654")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c2d0e4")
	env.ambient_light_energy = 0.65
	world_env.environment = env
	scene.add_child(world_env)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(7.7,5.7,10.5)
	camera.look_at(Vector3(0,1.45,0.1))
	camera.fov = 42
	camera.current = true
	var sun := DirectionalLight3D.new()
	scene.add_child(sun)
	sun.rotation_degrees = Vector3(-45,-35,0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	var fill := OmniLight3D.new()
	scene.add_child(fill)
	fill.position = Vector3(-4,4,3)
	fill.omni_range = 16
	fill.light_energy = 1.8
	for i in 12:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty():
		push_error("Empty render")
		quit(2)
		return
	var result := frame.save_png(ProjectSettings.globalize_path("res://godot-preview.png"))
	if result != OK:
		push_error("Could not save preview")
		quit(3)
		return
	print("GODOT_PREVIEW_PASS ", frame.get_size(), " ", RenderingServer.get_video_adapter_name())
	quit(0)
