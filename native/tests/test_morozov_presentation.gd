extends SceneTree
## Real imported art, mesh budgets, animation, multi-touch and locomotion.
const Demo = preload("res://native/morozov_destructible_demo.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _press(index: int, pos: Vector2, down: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = down
	return event

func _run() -> void:
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	var street = demo.get_node("WinterStreet")
	var cars = street.get_node("ParkedCars")
	assert(cars.cars.size() == 5)
	assert(cars.shared_mesh.get_surface_count() >= 5)
	assert(cars.triangles_per_car > 1500 and cars.triangles_per_car < 5700)
	assert(cars.shadow_mesh.surface_get_array_index_len(0)<=1800)
	for car in cars.cars:
		assert(car.get_node("SculptedCar").mesh == cars.shared_mesh)
		var proxy = car.get_node("SculptedCar/BodyShadow")
		assert(proxy.mesh==cars.shadow_mesh and proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert(car.get_child(1) is CollisionShape3D)
	for label in ["Flat_01","Flat_02","Shop","Workshop"]:
		var room = demo.interiors.get_node(label)
		assert(room.get_node("RoomShell").mesh.get_surface_count()==1)
		assert(room.find_children("*","CollisionShape3D",true,false).size()>=8)
	var dressing = demo.get_node("StreetDressing")
	assert(dressing.get_child(0).multimesh.mesh.surface_get_array_index_len(0)<=90)
	assert(dressing.real_tree_assets and dressing.tree_count == 16)
	assert(dressing.batch_count >= 20)
	assert(street.lighting.fixture_count == 14)
	assert(street.lighting.lights.size() == 14)
	# These files already belong to the project; this should not silently
	# accept a fallback in the normal full checkout.
	assert(street.lighting.lamp_asset_used)
	assert(street.materials["asphalt"].albedo_texture.get_width() == 1024)
	assert(street.materials["concrete"].normal_texture.get_width() == 1024)
	var weather = demo.get_node("Weather")
	assert(weather.environment.sky.sky_material is ProceduralSkyMaterial)
	var profile = preload("res://native/morozov_visual_profile.gd")
	var spec: Dictionary = profile.Quality.new().preset(profile.selected(),profile.mobile(),RenderingServer.get_current_rendering_method())
	assert(is_equal_approx(root.scaling_3d_scale,spec.scale))
	assert(root.msaa_3d==spec.msaa)
	assert(street.materials.ice.normal_enabled and street.materials.ice.clearcoat_enabled)
	assert(street.lighting.lights[0].distance_fade_enabled)
	if profile.mobile():
		assert(not weather.environment.ssr_enabled and not weather.environment.ssao_enabled)
	var frost: float = demo.districts.basic.get_shader_parameter("frost")
	var snow = demo.get_node("Snowfall").particles
	assert(snow.draw_pass_1.material.albedo_texture is GradientTexture2D)
	assert(snow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var breeze: float = snow.process_material.gravity.x
	weather.set_weather(2)
	assert(snow.process_material.gravity.x>breeze)
	assert(demo.districts.basic.get_shader_parameter("frost")>frost)
	var day: float = street.lighting.lights[0].light_energy
	weather.set_weather(1)
	assert(demo.districts.basic.get_shader_parameter("winter_night"))
	assert(street.lighting.lights[0].light_energy > day)
	assert(weather.environment.sky.sky_material.sky_top_color.b < .1)
	assert(demo.districts.masonry.get_shader_parameter("after_dark"))
	assert(demo.districts.tower_material.get_shader_parameter("after_dark"))
	weather.set_weather(0)
	assert(not demo.districts.basic.get_shader_parameter("winter_night"))
	var player = demo.player
	var hands = player.viewmodel
	assert(hands.arms.size() == 2)
	assert(hands.coat.normal_texture != null)
	var rest: Vector3 = hands.arms[1].position
	hands.play_action("rewind")
	hands.update_pose(.1, Vector3.ZERO, true, false)
	assert(hands.action == "rewind")
	assert(hands.arms[1].position.distance_to(rest) > .03)
	assert(hands.indicator.emission_energy_multiplier > .45)
	for i in 10:
		hands.update_pose(.1, Vector3.ZERO, true, false)
	assert(hands.action.is_empty())
	assert(is_equal_approx(hands.indicator.emission_energy_multiplier, .45))
	var touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	var screen := root.get_visible_rect().size
	var center: Vector2 = touch.stick_center(screen)
	var radius: float = touch.stick_radius(screen)
	var stick_pos := center - Vector2(0, radius * .62)
	assert(touch.handle_touch(_press(0, stick_pos, true)))
	var magnitude: float = player.touch_move.length()
	assert(magnitude > .3 and magnitude < .8)
	var look_pos := screen * Vector2(.55, .30)
	assert(touch.handle_touch(_press(1, look_pos, true)))
	assert(touch.look_index == 1 and touch.stick_index == 0)
	var rotation_before: float = player.rotation.y
	var look := InputEventScreenDrag.new()
	look.index = 1
	look.position = look_pos + Vector2(20, 5)
	look.relative = Vector2(20, 5)
	assert(touch.handle_touch(look))
	assert(not is_equal_approx(player.rotation.y, rotation_before))
	assert(is_equal_approx(player.touch_move.length(), magnitude))
	var run_pos: Vector2 = screen * touch.ACTIONS["RUN"]
	assert(touch.handle_touch(_press(2, run_pos, true)))
	assert(player.touch_sprint)
	touch.handle_touch(_press(2, run_pos, false))
	assert(not player.touch_sprint)
	var start: Vector3 = player.global_position
	for i in 20:
		await physics_frame
	assert(Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length() > .2)
	touch.handle_touch(_press(0, stick_pos, false))
	assert(player.touch_move == Vector2.ZERO and touch.look_index == 1)
	touch.reset_touches()
	assert(touch.touches.is_empty() and touch.look_index == -1)
	assert(not player.touch_sprint and not player.touch_jump)
	assert(not demo.debug_panel.visible)
	print("PASS: shared parked meshes, %d triangles/car, 14 imported lamps, 16 firs with LOD, photographic PBR, sky/weather, hands, analog motion + independent touch" % cars.triangles_per_car)
	quit(0)
