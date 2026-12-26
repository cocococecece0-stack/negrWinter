extends SceneTree
## QA-only full-night lighting experiment in the real production city.
## The existing shipped night is twilight; this is a capture preview, not a shipped preset.
const FPS := 15
const FRAMES := 90
const DT := 1.0 / 60.0
const PHOTO_FRAMES := [9, 44, 79]
const TAKES := ["clear-night"]
var game
var touch
var take := "clear-day"
var out := "/tmp/weather-output"
var validate := false
var desktop := false
var clean := false
var still_only := false
var wet := 0.0

func _initialize() -> void:
	call_deferred("record")

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func record() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take = arg.trim_prefix("--take=")
		elif arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		elif arg == "--validate": validate = true
		elif arg == "--desktop": desktop = true
		elif arg == "--clean": clean = true
		elif arg == "--still-only": still_only = true
	if not take in TAKES or not out.is_absolute_path():
		fail("Unknown weather take or non-absolute output location.")
		return
	if FileAccess.file_exists("user://tide.cfg") or (not validate and DisplayServer.get_name()=="headless"):
		fail("Use empty XDG_DATA_HOME and a renderer for frame capture.")
		return
	var dir := out.path_join(take)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		fail("Cannot create output directory: "+dir)
		return
	AudioServer.set_bus_mute(0,true)
	game = load("res://native/main.tscn").instantiate()
	game.mobile = not desktop
	game.args = PackedStringArray([] if desktop else ["--touch"])
	game.quality = 1 if desktop else 0
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	game.smoke = true # isolate profile and disable incidental external input
	game.music.stop()
	game.ui.visible = not (desktop or clean)
	if not desktop: touch = game.ui.touch
	await process_frame
	if touch: touch.layout()
	var site := 3 if take=="clear-day" else (1 if take=="storm" else 0)
	game.travel(site)
	game.day = take in ["clear-day","rain"]
	game.weather = 0 if take=="rain" else (2 if take=="storm" else 1)
	game.atmosphere()
	apply_deep_night()
	# Each first frame is a different real location or view. The clear-night
	# walk uses the lamp-lined avenue; rain is from its cafe pavement.
	if take == "rain":
		game.hero.position = Vector3(10.4,0,35.)
		game.yaw = .15
		game.pitch = -.055
	elif take == "clear-night":
		game.hero.position = Vector3(-7.,0,39.)
		game.yaw = -.10
		game.pitch = .14
	elif take == "clear-day":
		game.pitch = .16
	else:
		game.pitch = .29
	for i in 24: game.move(DT)
	wet = float(game.city.pavement.get_shader_parameter("wet"))
	var wet_expected: float = [.89,.08,1.0][int(game.weather)]
	if absf(wet-wet_expected) > .001 or game.rain.emitting != (take in ["rain","storm"]):
		fail("Shipped weather preset did not activate.")
		return
	# Pick and replay a seed with one unmodified lightning event in the middle
	# of this six-second shot. No direct adjustment to lighting or skyflash.
	if take == "storm": choose_storm_seed()
	if not validate:
		for i in 4: await RenderingServer.frame_post_draw
	var p: Vector3 = game.hero.position
	var distance := 0.0
	var flash_indices: Array[int] = []
	var frames_written := 0
	var resolution := Vector2i.ZERO
	var samples := []
	for f in FRAMES:
		control(f)
		for i in 4:
			game.seconds += DT
			game.move(DT)
			game.tasks(DT)
			game.retreat.tick(DT,game.hero.position,game.cam,true,true)
		var pos: Vector3 = game.hero.position
		distance += pos.distance_to(p)
		p = pos
		if game.skyflash > .05: flash_indices.append(f)
		if f % 15 == 0: samples.append([f,pos.x,pos.y,pos.z,game.sun.light_energy])
		if touch: touch.update_state()
		game.ui.paint()
		if not validate:
			await RenderingServer.frame_post_draw
			if not still_only or f in PHOTO_FRAMES:
				var im: Image = root.get_texture().get_image()
				if im==null or im.is_empty() or im.save_png(dir.path_join("%04d.png"%f)) != OK:
					fail("Missing or unsavable game viewport.")
					return
				resolution = im.get_size()
				frames_written += 1
	if desktop:
		key_w(false)
		Input.action_release("ui_right")
	if distance < 2.0 or (take=="storm" and flash_indices.is_empty()):
		fail("Insufficient movement or no native storm flash: "+str([distance,flash_indices]))
		return
	var report := {"take":take,"lighting":"deep-night capture-only preview","shipped_night_preset":false,"location":game.locations[site],"native_scene":"res://native/main.tscn","weather_index":game.weather,"day":game.day,"rain_emitting":game.rain.emitting,"emission_ratio":game.rain.amount_ratio,"asphalt_wet":wet,"native_flash_frames":flash_indices.size(),"lightning_frame_indices":flash_indices,"camera_path_samples":samples,"hero_path_m":distance,"validation_only":validate,"renderer":RenderingServer.get_current_rendering_method(),"mobile_profile":game.mobile,"physical_device":false,"hud":game.ui.visible,"viewport":str(resolution),"media_seconds":6.0,"capture_fps_not_performance":FPS,"frames_written":frames_written}
	var file := FileAccess.open(dir.path_join("capture.json"),FileAccess.WRITE)
	if not file:
		fail("Could not write weather report.")
		return
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print("WEATHER CAPTURE ", JSON.stringify(report))
	quit()

func choose_storm_seed() -> void:
	for candidate in range(1,257):
		seed(candidate)
		var flashes := []
		for step in FRAMES*4:
			if randf()<DT*.15: flashes.append(step)
		if flashes.size()==1 and flashes[0]>100 and flashes[0]<236:
			seed(candidate)
			return
	seed(10)

func key_w(down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func control(f: int) -> void:
	var t := float(f)/float(FRAMES-1)
	var mag := .64 if take=="storm" else (.83 if take=="rain" else .76)
	var lateral := (.14 if take=="clear-day" else -.085)*sin(t*TAU)
	var delta_x := (1.05 if take in ["clear-day","storm"] else -.95)*sin(t*PI*1.7)
	var delta_y := (.80 if take=="rain" else -.55)*sin(t*TAU)
	if desktop:
		if f==1: key_w(true)
		if f==67: key_w(false)
		if f==10: Input.action_press("ui_right",.40)
		if f==35: Input.action_release("ui_right")
		var mouse := InputEventMouseMotion.new()
		mouse.relative = Vector2(delta_x,delta_y)*1.65
		game.smoke = false
		game._input(mouse)
		game.smoke = true
	else:
		var target: Vector2 = touch.center+Vector2(lateral,-mag)*93.
		if f==0:
			touch.simulate(1,target,true)
			touch.simulate(2,touch.size*Vector2(.59,.43),true)
		else:
			var stick := InputEventScreenDrag.new()
			stick.index = 1
			stick.position = target
			touch.handle(stick)
			var look := InputEventScreenDrag.new()
			look.index = 2
			look.relative = Vector2(delta_x,delta_y)
			touch.handle(look)

func apply_deep_night() -> void:
	var original_pano: Texture2D = game.sky.get_shader_parameter("pano")
	game.sky.shader = load("res://tools/deep_night_sky.gdshader")
	game.sky.set_shader_parameter("pano", original_pano)
	game.sky.set_shader_parameter("storm", .12)
	game.sky.set_shader_parameter("dawn", 0.)
	game.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	game.env.ambient_light_color = Color("526487")
	game.env.ambient_light_energy = .22
	game.env.ambient_light_sky_contribution = .10
	game.env.fog_light_color = Color("17263c")
	game.env.tonemap_exposure = 1.0
	game.sun.light_color = Color("9bb8eb")
	game.sun.light_energy = .075
	game.sun.rotation_degrees = Vector3(-42., -14., 0.)
	game.weather_fill.light_energy = .025
	game.city.set_daylight(false)
