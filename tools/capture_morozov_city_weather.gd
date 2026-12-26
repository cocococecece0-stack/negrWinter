extends SceneTree
## Read-only scenic camera tour of the real Morozov sandbox; no gameplay changes.
const SCENE = preload("res://native/morozov_destructible_demo.tscn")
const FRAMES := 90
const FPS := 15
var output := "/tmp/morozov-tour"
var take := "blue-hour"
var demo
var weather
var camera: Camera3D

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take = arg.trim_prefix("--take=")
		elif arg.begins_with("--out="): output = arg.trim_prefix("--out=")
	if not take in ["blue-hour", "night", "blizzard", "river-port"] or not output.is_absolute_path():
		push_error("Invalid tour options")
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		push_error("Actual renderer required")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	demo = SCENE.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	current_scene = demo
	weather = demo.get_node("Weather")
	camera = demo.player.camera
	var start := Vector3(0.1, 1.1, 22.0)
	var finish := Vector3(0.1, 1.1, 12.8)
	var focus := Vector3(-1.5, 2.0, 0.0)
	if take == "river-port":
		if not demo.districts.travel(3):
			push_error("Cannot enter live river port")
			quit(1)
			return
		var origin: Vector3 = demo.districts.point(3)
		start = origin + Vector3(0, 1.1, 43)
		finish = origin + Vector3(1.0, 1.1, 29)
		focus = demo.districts.relay(3) + Vector3.UP * 3
	# Actual geometry and weather remain active; photo mode moves only the view.
	demo.player.set_physics_process(false)
	demo.player.set_process_unhandled_input(false)
	demo.districts.set_physics_process(false)
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.player.viewmodel.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var mode := 1 if take == "night" else (2 if take == "blizzard" else 0)
	weather.set_weather(mode)
	demo.player.global_position = start
	camera.look_at(focus)
	for warm in 30:
		await process_frame
		await RenderingServer.frame_post_draw
	var sz := Vector2i.ZERO
	for i in FRAMES:
		var t := float(i) / float(FRAMES - 1)
		var ease := smoothstep(0.0, 1.0, t)
		demo.player.global_position = start.lerp(finish, ease) + Vector3(.35*sin(t*PI), .05*sin(t*TAU), 0)
		camera.look_at(focus + Vector3(.9*sin(t*PI), 1.2*ease, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		var im: Image = root.get_texture().get_image()
		if im == null or im.is_empty() or im.save_png(output.path_join("%04d.png" % i)) != OK:
			push_error("Viewport capture failed")
			quit(1)
			return
		sz = im.get_size()
	if int(weather.mode) != mode or demo.player.global_position.distance_to(start) < 5.0:
		push_error("Camera route/weather not active")
		quit(1)
		return
	var report := {
		"take": take, "weather_mode": mode, "weather_name": weather.NAMES[mode],
		"sun_energy": weather.sun.light_energy, "fog_density": weather.environment.fog_density,
		"camera_distance_m": demo.player.global_position.distance_to(start),
		"frames": FRAMES, "capture_fps": FPS, "actual_game_fps_not_measured": true,
		"viewport": [sz.x, sz.y], "renderer": RenderingServer.get_current_rendering_method(),
		"mode": "real Godot scenic camera tour; no simulated combat or gameplay input",
		"physical_device": false, "sandbox_run": true}
	var f := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	if f == null:
		quit(1)
		return
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("MOROZOV_TOUR PASS ", JSON.stringify(report))
	quit()
