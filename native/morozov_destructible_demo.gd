extends Node3D
## Standalone vertical-slice test. Open res://native/morozov_destructible_demo.tscn.
## D damages selected section; R rewinds it; G rewinds the sector; F5 saves.
var world
var target_index := 0
var sections: Array[String] = []

func _ready() -> void:
	world = preload("res://native/world_state.gd").new()
	world.name = "WorldState"
	add_child(world)
	var ground := MeshInstance3D.new()
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(34, 0.3, 34)
	ground.mesh = ground_mesh
	ground.position.y = -0.2
	add_child(ground)
	var camera := Camera3D.new()
	camera.position = Vector3(19, 16, 25)
	camera.look_at(Vector3(0, 7, 0))
	camera.current = true
	add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, -32, 0)
	add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.33, 0.42, 0.51)
	add_child(environment)
	for floor_index in 5:
		for column in 3:
			var id := "morozov/north/demo/floor_%02d/section_%02d" % [floor_index, column]
			var mesh := MeshInstance3D.new()
			var cube := BoxMesh.new()
			cube.size = Vector3(3.6, 2.7, 2.2)
			mesh.mesh = cube
			mesh.position = Vector3((column - 1) * 3.8, 1.5 + floor_index * 2.9, 0)
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(0.53, 0.57, 0.61) if (floor_index + column) % 2 == 0 else Color(0.69, 0.66, 0.58)
			mesh.material_override = material
			add_child(mesh)
			world.register_object(id, mesh)
			sections.append(id)
	world.load_world()
	print("Morozov demo: D damage, R rewind selected, G rewind sector, Tab select section, F5 save")

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_TAB:
			target_index = (target_index + 1) % sections.size()
			print("Selected: ", sections[target_index])
		KEY_D:
			world.damage(sections[target_index], 100.0)
		KEY_R:
			world.rewind_object(sections[target_index])
		KEY_G:
			world.rewind_sector()
		KEY_F5:
			world.save_world()
