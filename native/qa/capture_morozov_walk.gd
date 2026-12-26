extends SceneTree
## Capture-only walk in the shipped winter quarter. Use --fixed-fps 12.
## The camera and movement controller are the actual scene's; the route is scripted.
## Run with -- --out=/absolute/path/to/frames, or -- --check to validate without a display.

const SCENE := preload("res://native/morozov_destructible_demo.tscn")
const FRAMES := 96
const SIZE := Vector2i(1218, 562)
var out := ""
var check_only := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--check":
			check_only = true
	_run.call_deferred()

func _walk_key(pressed: bool) -> void:
	var input := InputEventKey.new()
	input.keycode = KEY_W
	input.physical_keycode = KEY_W
	input.pressed = pressed
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func _run() -> void:
	if not check_only:
		if out.is_empty() or not out.is_absolute_path() or DisplayServer.get_name() == "headless":
			printerr("Capture needs a renderer and --out=/absolute/path. For a dry run pass --check.")
			quit(1)
			return
		if DirAccess.make_dir_recursive_absolute(out) != OK:
			printerr("Cannot create capture output: ", out)
			quit(1)
			return
	root.size = SIZE
	var demo := SCENE.instantiate()
	root.add_child(demo)
	current_scene = demo
	var player: CharacterBody3D = demo.get_node("Player")
	var camera := root.get_camera_3d()
	if camera == null or camera.get_parent() != player:
		printerr("Real player camera is not active")
		quit(1)
		return
	# Remove only the developer hotkey/status readout. Mission HUD and scenery stay intact.
	var debug_label: Label = demo.get("status")
	debug_label.get_parent().hide()
	# Begin at the edge of the street, facing the detailed front (south-facing) facade.
	player.global_position = Vector3(-6.7, 1.4, -19.4)
	player.rotation.y = deg_to_rad(-170.0)
	camera.rotation.x = deg_to_rad(9.0)
	for _warmup in range(10):
		await process_frame
	var start := player.global_position
	for i in range(FRAMES):
		var t := float(i) / 12.0
		# Approach on the sidewalk, then look up from the snow to the upper balconies.
		var approach := smoothstep(0.3, 3.0, t)
		var look_up := smoothstep(2.5, 6.1, t)
		var settle := smoothstep(6.1, 7.85, t)
		player.rotation.y = deg_to_rad(-170.0 + 18.0 * approach + 6.0 * look_up - 7.0 * settle)
		camera.rotation.x = deg_to_rad(9.0 + 27.0 * look_up - 6.0 * settle)
		if i == 2:
			_walk_key(true)
		if i == 32:
			_walk_key(false)
		await process_frame
		if not check_only:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if image == null or image.is_empty() or image.get_size() != SIZE:
				printerr("Missing or incorrectly sized viewport readback at frame ", i)
				quit(1)
				return
			if image.save_png(out.path_join("frame_%04d.png" % i)) != OK:
				printerr("Cannot save captured frame ", i)
				quit(1)
				return
	_walk_key(false)
	print("MOROZOV_WALK start=", start, " end=", player.global_position, " frames=", FRAMES,
		" check_only=", check_only, " size=", SIZE, " backend=", DisplayServer.get_name())
	if player.global_position.distance_to(start) < 7.0 or player.global_position.y < -1.0:
		printerr("Street walk did not complete")
		quit(1)
		return
	quit(0)
