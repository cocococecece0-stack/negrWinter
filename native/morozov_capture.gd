extends SceneTree
## CI-only actual viewport images. No mockups or headless render claims.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/morozov-frames"

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Morozov capture requires a real display renderer.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.player.set_physics_process(false)
	demo.player.global_position = Vector3(0, 1.10, 19)
	demo.player.camera.look_at(Vector3(-1.5, 1.70, 6.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var weather = demo.get_node("Weather")
	for index in 3:
		weather.set_weather(index)
		await create_timer(.4).timeout
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var name: String = ["blue-hour", "night", "blizzard"][index]
		if root.get_texture().get_image().save_png(OUTPUT + "/" + name + ".png") != OK:
			push_error("Could not capture Morozov " + name)
			quit(1)
			return
	weather.set_weather(0)
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.player.viewmodel.hide()
	demo.player.global_position = Vector3(-.85, 1.0, 18.5)
	demo.player.camera.look_at(Vector3(-3.0, .72, 16.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + "/parked-car.png") != OK:
		quit(1)
		return
	for shot in [["workshop", Vector3(15,1,7.6),Vector3(15,1.3,2)],["flat",Vector3(-15,1,7.6),Vector3(-15,1.3,2)],["collapse",Vector3(-4,1,10),Vector3(-3.8,5,0)]]:
		demo.player.global_position = shot[1]
		demo.player.camera.look_at(shot[2])
		if shot[0] == "collapse":
			demo.structure.damage_section(demo.structure.sections[0],100.0)
			await create_timer(.48).timeout
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT + "/" + shot[0] + ".png") != OK:
			quit(1)
			return
	demo.structure.rewind_all()
	demo.get_node("MissionHUD").show()
	demo.mission._set_stage(3)
	demo.player.global_position = Vector3(0, 1, 19)
	demo.player.camera.look_at(Vector3(-1.5, 1.70, 6.0))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if not demo.mission.completed or root.get_texture().get_image().save_png(OUTPUT + "/extraction.png") != OK:
		quit(1)
		return
	demo.transit.toggle()
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + "/district-map.png") != OK:
		quit(1)
		return
	# Camera-only tour. Unlock is transient and never writes the campaign.
	demo.districts.signals = 255
	for index in [3,8]:
		if not demo.transit.opened: demo.transit.toggle()
		demo.transit.choose(index)
		demo.player.set_physics_process(false)
		demo.player.camera.look_at(demo.districts.relay(index)+Vector3.UP*4)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var filename := "river-port" if index == 3 else "aurelia"
		if root.get_texture().get_image().save_png(OUTPUT + "/" + filename + ".png") != OK:
			quit(1)
			return
	print("MOROZOV_CAPTURE PASS: eleven Godot viewport frames, ", RenderingServer.get_current_rendering_method())
	quit(0)
