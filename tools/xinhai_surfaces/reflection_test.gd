extends SceneTree
## Render-only control. The water shader receives no information about an
## unlit red object. Detect its reflection below the real object's silhouette.
const HUB := Vector3(12000, 0, 0)
const Grid = preload("res://native/xinhai_surfaces/water_grid.gd")

func _initialize():
	call_deferred("_run")

func _measure(box: MeshInstance3D, x: float) -> Vector2:
	box.position = HUB + Vector3(x, 1.15, -6.)
	for i in 5:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if OS.has_environment("XH_OUTPUT"):
		image.save_png(OS.get_environment("XH_OUTPUT").path_join("control_%d.png" % int(x)))
	var sum := 0.
	var count := 0.
	for row in range(roundi(.53 * image.get_height()), image.get_height()):
		for col in image.get_width():
			var rgb := image.get_pixel(col, row)
			if rgb.r > .14 and rgb.r > 1.6 * maxf(rgb.g, rgb.b):
				sum += (col + .5) / image.get_width()
				count += 1.
	return Vector2(sum / maxf(count, 1.), count / (image.get_width()*image.get_height()))

func _run():
	if DisplayServer.get_name() == "headless":
		push_error("Reflection test needs a rendering device")
		quit(2)
		return
	var renderer := RenderingServer.get_current_rendering_method()
	var fast := OS.has_environment("XH_FAST")
	if fast:
		root.msaa_3d = Viewport.MSAA_DISABLED
	else:
		root.msaa_3d = Viewport.MSAA_2X if renderer == "mobile" and not OS.has_environment("XH_MSAA4") else Viewport.MSAA_4X
	var material := ShaderMaterial.new()
	material.shader = preload("res://native/xinhai_surfaces/visit.gd").water_shader(fast,renderer,root.msaa_3d)
	material.set_shader_parameter("full_detail", RenderingServer.get_current_rendering_method()=="forward_plus")
	print("XH_SHADER ", material.shader.resource_path, " msaa=", root.msaa_3d)
	material.set_shader_parameter("horizon", Color("405462"))
	material.set_shader_parameter("zenith", Color("1b274e"))
	var water := MeshInstance3D.new()
	water.mesh = Grid.new(material, 1.).near_mesh
	water.material_override = material
	water.transform = Transform3D(Basis.from_scale(Vector3(100, .1, 20)), HUB + Vector3.DOWN * .7)
	root.add_child(water)
	var box := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(3.3, 3.6, 1.)
	box.mesh = block
	var signal_mat := StandardMaterial3D.new()
	signal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	signal_mat.albedo_color = Color(1,0,0)
	box.material_override = signal_mat
	root.add_child(box)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = HUB + Vector3(0, 1.4, 6)
	camera.look_at(HUB + Vector3(0, -.65, -3.))
	camera.current = true
	var left := await _measure(box, -3.)
	var right := await _measure(box, 3.)
	box.hide()
	var empty := await _measure(box, 0.)
	print("XH_CONTROL left=",left," right=",right," empty=",empty)
	var fallback := renderer == "gl_compatibility" or fast
	if empty.y > .0001 or (fallback and maxf(left.y,right.y) > .0001) or (not fallback and (left.y < .002 or right.y < .002 or right.x-left.x < .1)):
		push_error("Reflected object did not follow the visible geometry")
		quit(1)
		return
	print("PASS: Xinhai ", "sky fallback" if fallback else "moving reflection")
	quit(0)
