extends SceneTree
## Run in the isolated GLB output directory, not in a player save.
const SIDES := {"pc":2048,"mobile":1024,"mobile_far":512}

func _initialize():
	call_deferred("_run")

func _studio():
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("17202a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dae4fb")
	env.ambient_light_energy = .56
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	root.add_child(world)
	var lamp := DirectionalLight3D.new()
	root.add_child(lamp)
	lamp.rotation_degrees = Vector3(-38,37,0)
	lamp.light_energy = 2.16
	lamp.light_color = Color("fff2d8")
	lamp.shadow_enabled = true
	lamp.directional_shadow_max_distance = 8.
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.35
	camera.position = Vector3(1.55,4.45,2.57)
	camera.look_at(Vector3(0,0,-.21))
	camera.current = true
	root.msaa_3d = Viewport.MSAA_4X

func _verify(model: Node, profile: String) -> int:
	var items := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		items.append(model)
	assert(items.size()==1)
	var mesh: Mesh = items[0].mesh
	assert(mesh.get_surface_count()==1)
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert(uv.size()==points.size() and tangents.size()==4*points.size() and not faces.is_empty())
	var mat := mesh.surface_get_material(0) as StandardMaterial3D
	assert(mat and mat.normal_enabled and mat.ao_enabled)
	for map in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture,mat.ao_texture]:
		assert(map and map.get_width()==SIDES[profile] and map.get_height()==SIDES[profile])
	assert(mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
	assert(mat.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE)
	assert(mat.ao_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_RED)
	var count := int(faces.size()/3)
	print("XH_GLB ",profile," triangles=",count," metres=",mesh.get_aabb().size," maps=",SIDES[profile])
	return count

func _run():
	var output := OS.get_environment("XH_OUTPUT")
	var render := DisplayServer.get_name()!="headless" and not output.is_empty()
	if render:
		DirAccess.make_dir_recursive_absolute(output)
		_studio()
	var previous := 2147483647
	for profile in SIDES:
		var model: Node = load("res://"+profile+".glb").instantiate()
		root.add_child(model)
		var count := _verify(model,profile)
		assert(count>0 and count<previous)
		previous = count
		if render:
			for frame in 6:
				await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.save_png(output.path_join(profile+".png"))==OK)
		model.free()
	print("PASS: Xinhai GLB imports, UV tangents and linear ORM channels")
	quit(0)
