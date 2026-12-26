extends SceneTree
## QA-only Linux recording tool. Instantiates the unmodified native game scene.
## Phone footage is a simulation of its production mobile HUD/input, not a device test.
const RATE := 24
const FRAMES := 144
const STEP := 1.0/60.0
const TAKES := ["city", "swing", "glide"]
var game
var touch
var folder := "/tmp/negrwinter-clips"
var validate := false
var clean := true
var failure := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var requested := "all"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): requested = arg.trim_prefix("--take=")
		elif arg.begins_with("--out="): folder = arg.trim_prefix("--out=")
		elif arg == "--validate": validate = true
		elif arg == "--capture-desktop": clean = true
	if (not requested in TAKES and requested != "all") or not folder.is_absolute_path():
		push_error("Invalid take or non-absolute output path.")
		quit(2)
		return
	if FileAccess.file_exists("user://tide.cfg") or (not validate and DisplayServer.get_name() == "headless"):
		push_error("Use a fresh XDG_DATA_HOME; PNG capture requires a real rasterizer.")
		quit(2)
		return
	AudioServer.set_bus_mute(0,true)
	game = load("res://native/main.tscn").instantiate()
	game.args = PackedStringArray(["--touch"])
	game.mobile = true
	game.quality = 1 if clean else 0
	root.add_child(game)
	current_scene = game
	# Preserve the game's actual controller while advancing physics at exactly 60 Hz.
	game.smoke = true
	game.music.stop()
	game.set_physics_process(false)
	touch = game.ui.touch
	await process_frame
	touch.layout()
	game.ui.visible = not clean
	for name in TAKES:
		if requested == "all" or requested == name:
			await record_take(name)
			if not failure.is_empty(): break
	if not failure.is_empty(): push_error(failure)
	quit(0 if failure.is_empty() else 1)

func stick(x: float, y: float) -> void:
	var pos: Vector2 = touch.center + Vector2(x,y)*93.0
	if not touch.hands.has(1):
		touch.simulate(1,pos,true)
	else:
		var ev := InputEventScreenDrag.new()
		ev.index = 1
		ev.position = pos
		touch.handle(ev)

func button(key: int, down: bool, finger := 2) -> void:
	if not down:
		touch.simulate(finger,Vector2.ZERO,false)
		return
	for b in touch.buttons:
		if b[1] == key:
			touch.simulate(finger,b[0].get_center(),true)
			return
	failure = "Missing native action button for take: "+str(key)

func motion(frame: int, name: String) -> void:
	match name:
		"city":
			if frame == 2: stick(0,-.52)
			if frame == 17: stick(0,-1)
			if frame in [26,49]: button(KEY_SPACE,true)
			if frame in [29,52]: button(KEY_SPACE,false)
			if frame == 39: stick(.18,-.99)
			if frame == 61: stick(.1,-.58)
		"swing":
			if frame == 1: stick(0,-.68)
			if frame in [3,40]: button(KEY_R,true)
			if frame in [32,66]: button(KEY_R,false)
			if frame == 12: button(KEY_SPACE,true,3)
			if frame == 26: button(KEY_SPACE,false,3)
			if frame == 40: stick(.1,-.82)
		"glide":
			if frame == 1: stick(-.05,-.81)
			if frame >= 25 and frame <= 54:
				stick(lerpf(-.05,.39,(frame-25)/29.0),-.84)
		"coupe":
			if frame == 2: button(KEY_E,true)
			if frame == 3: button(KEY_E,false)
			if frame == 5: stick(0,-1)
			if frame >= 29 and frame < 45: stick(.21*sin((frame-29)*PI/16.),-.94)
			if frame == 45: stick(0,-.93)
			if frame == 62:
				touch.simulate(1,Vector2.ZERO,false)
				button(KEY_SPACE,true)
			if frame == 70: button(KEY_SPACE,false)

func record_take(name: String) -> void:
	var output := folder.path_join(name)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		failure = "Cannot create output: "+output
		return
	touch.reset()
	game.travel(0)
	game.day = true
	game.weather = 0
	game.atmosphere()
	# An explicit start mark before recording; once recording starts movement is continuous.
	if name == "glide":
		game.hero.position = Vector3(677,89,693)
		game.vel = Vector3(9,-13,-6)
		game.grounded = false
	# Let the native tracking camera and grounded state settle on location.
	for i in 4 if name == "glide" else 16:
		game.move(STEP)
	touch.update_state()
	game.ui.paint()
	if not validate:
		for i in 2: await RenderingServer.frame_post_draw
	var start: Vector3 = game.hero.position
	var before := start
	var distance := 0.0
	var web_frames := 0
	var gliding_frames := 0
	var driving_frames := 0
	var airborne_frames := 0
	var dual_frames := 0
	var samples := []
	var resolution := Vector2i.ZERO
	for f in FRAMES:
		if f%2==0: motion(floori(f/2.),name)
		if not failure.is_empty(): return
		for i in (2 if f%2==0 else 3):
			game.seconds += STEP
			game.move(STEP)
		touch.update_state()
		game.ui.paint()
		var p: Vector3 = game.hero.position
		distance += before.distance_to(p)
		before = p
		web_frames += int(game.anchor != null and game.cord.visible)
		gliding_frames += int(game.flying and game.auto_glide)
		driving_frames += int(game.car.occupied)
		airborne_frames += int(not game.grounded)
		dual_frames += int(touch.hands.size() >= 2)
		if f % 6 == 0: samples.append([f,p.x,p.y,p.z])
		if not validate:
			# Capture-only close shot, restore production tracking camera after rendering.
			var saved: Transform3D = game.cam.global_transform
			var old_fov: float = game.cam.fov
			var body: Vector3 = game.hero.global_position
			var local_offset := Vector3(3.05,1.72,2.7) if name=="city" else Vector3(3.8,2.1,4.8)
			var look := body+Vector3.UP*1.1
			game.cam.global_position = body+game.hero.global_basis*local_offset
			game.cam.look_at(look,Vector3.UP)
			game.cam.fov = 52.
			await RenderingServer.frame_post_draw
			var im: Image = root.get_texture().get_image()
			if im == null or im.is_empty():
				failure = "Missing rendered frame"
				return
			resolution = im.get_size()
			if im.save_png(output.path_join("%04d.png" % f)) != OK:
				failure = "PNG write failed"
				return
			game.cam.global_transform = saved
			game.cam.fov = old_fov
	if distance < 4 or (name == "glide" and gliding_frames<12) or (name == "coupe" and driving_frames<20) or (name == "swing" and (web_frames<5 or dual_frames<12)) or (name == "city" and airborne_frames<2):
		failure = "Insufficient gameplay motion: %s travel=%.1f swing=%d glide=%d car=%d jump=%d" % [name,distance,web_frames,gliding_frames,driving_frames,airborne_frames]
		return
	var report := {"take":name,"captured":not validate,"rendered_frames":0 if validate else FRAMES,"fps_for_playback_only":RATE,"simulated_seconds":float(FRAMES)/RATE,"physics_hz":60,"touch_hud_visible":game.ui.visible,"physical_phone":false,"renderer":RenderingServer.get_current_rendering_method(),"resolution":str(resolution),"path_m":distance,"uses_original_scene":"res://native/main.tscn","web_frames":web_frames,"glide_frames":gliding_frames,"coupe_frames":driving_frames,"airborne_frames":airborne_frames,"multiple_touch_frames":dual_frames,"samples_frame_x_y_z":samples}
	var file := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	if file == null:
		failure = "JSON report write failed"
		return
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print("GAMEPLAY QA ", JSON.stringify(report))
