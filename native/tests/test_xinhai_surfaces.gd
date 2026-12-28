extends "res://native/tests/test_aurelia.gd"
## Water and local ground ownership across streaming and repeat visits.
const HUB := Vector3(12000, 0, 0)

func _settle():
	await process_frame
	await process_frame

func _go(at: Vector3):
	p.position = HUB + at
	city.stream(p.position)
	await _settle()

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3, "aurelia_ending":"send"}, true)
	assert(city.travel(9))
	p.set_physics_process(false)
	var expected: PackedInt32Array = city.tiles[Vector2i(120,0)].get_shape_owners()
	await _go(Vector3(12, 1, -11))
	var visit = city.line.get_node("Surfaces")
	assert(visit and visit.city == city)
	var paving: ShaderMaterial = city.line.view.paving
	assert(paving != city.basic)
	for key in ["cement", "cement_n", "cement_arm", "cast_stone", "cast_stone_n", "cast_stone_arm"]:
		var tile: Texture2D = paving.get_shader_parameter(key)
		assert(tile and tile.get_size() == Vector2.ONE*1024.)
	for key in ["soil", "soil_n", "soil_r"]:
		var tile: Texture2D = paving.get_shader_parameter(key)
		if not paving.get_shader_parameter("economy"):
			assert(tile and tile.get_size() == Vector2.ONE*1024.)
	assert(paving.get_shader_parameter("asphalt") == city.basic.get_shader_parameter("asphalt"))
	var renderer := RenderingServer.get_current_rendering_method()
	var fast := bool(paving.get_shader_parameter("economy"))
	assert(city.canal.water.shader == visit.water_shader(fast,renderer,root.msaa_3d))
	assert(visit.water_shader(true,"mobile",0)==visit.water_shader(false,"gl_compatibility",0))
	assert(visit.water_shader(false,"mobile",1)!=visit.water_shader(false,"mobile",2))
	var ssr: bool = demo.weather_environment.environment.ssr_enabled
	assert(is_instance_valid(visit.film) == (not fast and not ssr))
	for mode in [3,1,2,0]:
		city.line.sky.select(mode)
		await _settle()
		if visit.film:
			assert(visit.film.visible == (mode==3))
			assert(visit.film.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(visit.film.mesh.get_mesh_arrays()[Mesh.ARRAY_INDEX].size()==6)
		assert(paving.get_shader_parameter("rain")==float(mode==3))
		assert(city.canal.water.get_shader_parameter("night")==(mode==1))
	var grid = visit.grid
	assert(grid.strips.size() == 5)
	var surface = grid.near_mesh
	var distant = grid.far_mesh
	assert(surface.get_aabb().size.is_equal_approx(Vector3(1,0,1)))
	assert(distant.get_aabb().is_equal_approx(surface.get_aabb()))
	assert(surface.center_offset == Vector3.UP*.5)
	assert(distant.get_mesh_arrays()[Mesh.ARRAY_INDEX].size() == 3*40)
	var near_count := 0
	for strip in grid.strips:
		assert(strip.material_override == city.canal.water)
		assert(strip.multimesh.instance_count == 1 and strip.multimesh.mesh != city.cube)
		assert(strip.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		# DummyRenderingServer has no MultiMesh transform readback.
		if DisplayServer.get_name() != "headless":
			var xf: Transform3D = strip.multimesh.get_instance_transform(0)
			assert(xf.basis.get_scale().is_equal_approx(Vector3(100, .1, 20)))
			assert(is_equal_approx((xf * surface.center_offset).y, -.65))
		if strip.multimesh.mesh == surface:
			near_count += 1
	assert(near_count == 2)
	assert(city.tiles[Vector2i(120,0)].get_shape_owners() == expected)
	await _go(Vector3(0, 1, -300))
	assert(grid.strips.is_empty())
	await _go(Vector3(241, 1, 13))
	assert(grid.strips.size() == 5)
	assert(city.travel(0))
	await _settle()
	assert(not is_instance_valid(visit) and not city.xinhai)
	assert(city.travel(9))
	await _settle()
	assert(city.line.get_node("Surfaces").grid.strips.size() == 5)
	assert(city.travel(0))
	demo.queue_free()
	await _settle()
	clear_slot()
	print("PASS: Xinhai surface streaming and water geometry")
	quit(0)
