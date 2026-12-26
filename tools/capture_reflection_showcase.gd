extends SceneTree
## Photo-mode flyby of the *existing* shared-world mirror and a separate winter street.
## Uses shipped geometry/materials/lighting. No scene file or player profile is edited.
const FRAMES := 72
const FPS := 12
var take := ""
var output := ""
var validate := false
var stills := false
var game
var camera: Camera3D
var report := {}
var error := ""
var ice_player: CharacterBody3D
var ice_start := Vector3.ZERO
var mirror_start := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
		elif arg.begins_with("--out="): output=arg.trim_prefix("--out=")
		elif arg=="--validate": validate=true
		elif arg=="--stills": stills=true
	_run.call_deferred()

func _run() -> void:
	if take not in ["mirror", "ice"] or not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("Require --take=mirror|ice --out=/absolute/frames")
		quit(2)
		return
	if not validate and DisplayServer.get_name()=="headless":
		printerr("Actual video requires a rendering display, not headless")
		quit(2)
		return
	if FileAccess.file_exists("user://tide.cfg"):
		printerr("Use a fresh profile for captures")
		quit(2)
		return
	AudioServer.set_bus_mute(0,true)
	if take=="mirror":
		game=load("res://native/main.tscn").instantiate()
		game.args=PackedStringArray(["--touch"])
		game.mobile=RenderingServer.get_current_rendering_method()!="forward_plus"
		game.quality=0 if game.mobile else 1
	else:
		game=load("res://native/morozov_destructible_demo.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	if take=="mirror":
		# Photo mode uses the game's own viewing camera and real mirror tick.
		game.set_physics_process(false)
		game.music.stop()
		game.ui.hide()
		game.day=true
		game.weather=1
		game.atmosphere()
		game.hero.global_position=Vector3(-6.28,0.03,13.6)
		game.hero.rotation.y=0.0
		camera=game.cam
		camera.current=true
		camera.fov=54
		_mirror_pose(0.)
		mirror_start=game.retreat.reflection_frames
	else:
		ice_player=game.get_node("Player")
		camera=root.get_camera_3d()
		if camera==null or camera.get_parent()!=ice_player:
			printerr("Expected actual native player camera")
			quit(1)
			return
		# Only the camera-visible HUD is hidden; no geometry or lighting edits.
		for n in game.find_children("*", "CanvasLayer", true, false):
			n.hide()
		var debug: Label=game.status
		debug.get_parent().hide()
		ice_player.position=Vector3(2.65,1.5,20.05)
		ice_player.rotation.y=deg_to_rad(8.)
		camera.rotation.x=deg_to_rad(-18.)
	for warm in 8:
		await process_frame
		if not validate:
			await RenderingServer.frame_post_draw
	if take=="ice": ice_start=ice_player.global_position
	var written:=0
	for i in FRAMES:
		var t:=float(i)/float(FRAMES-1)
		if take=="mirror":
			_mirror_pose(t)
		else:
			_ice_pose(i,t)
		await process_frame
		if not validate:
			await RenderingServer.frame_post_draw
			if not stills or i in [0,36,71]:
				var im: Image=root.get_texture().get_image()
				if im==null or im.is_empty() or im.save_png(output.path_join("%04d.png"%i))!=OK:
					error="Missing game framebuffer at "+str(i)
					break
				written+=1
				report["size"]=[im.get_width(),im.get_height()]
			if take=="mirror" and i==36:
				var reflected: Image=game.retreat.mirror_view.get_texture().get_image()
				if reflected==null or reflected.is_empty():
					error="Missing live mirror viewport"
					break
				# Verify that the auxiliary pass is a scene, not an empty color buffer.
				reflected.resize(64,36,Image.INTERPOLATE_BILINEAR)
				var lo:=1.0
				var hi:=0.0
				for y in 36:
					for x in 64:
						var pixel:=reflected.get_pixel(x,y).get_luminance()
						lo=minf(lo,pixel)
						hi=maxf(hi,pixel)
				report["reflected_luma_range"]=[lo,hi]
				if hi-lo<0.045:
					error="Live mirror viewport is blank"
					break
	if take=="mirror":
		var updates: int=game.retreat.reflection_frames-mirror_start
		report["actual_mirror_updates"]=updates
		report["same_world"]=game.retreat.mirror_view.world_3d==game.get_world_3d()
		report["implementation"]="native reflected camera and SubViewport, not SSR"
		if updates<30 or not report["same_world"] or not game.retreat.mirror_material.get_shader_parameter("active_mirror"):
			error="Game's actual mirror was inactive"
	else:
		_key(false)
		report["walk_m"]=ice_player.position.distance_to(ice_start)
		var street: Node3D=game.get_node("WinterStreet")
		report["wet_roughness"]=street.get("materials")["asphalt"].roughness
		report["ice_roughness"]=street.get("materials")["ice"].roughness
		report["implementation"]="existing wet/icy materials; not claimed to be a live planar reflection"
		if float(report["walk_m"])<1.0 or ice_player.position.y< -1.: error="Street route did not progress"
	report["take"]=take
	report["captured_frames"]=written
	report["physical_phone"]=false
	report["renderer"]=RenderingServer.get_current_rendering_method()
	report["capture_fps"]=FPS
	report["mode"]="photo-mode camera; no simulated weapon interactions"
	var file:=FileAccess.open(output.path_join("capture.json"),FileAccess.WRITE)
	if file==null: error="Cannot save report"
	else:
		file.store_string(JSON.stringify(report,"  "))
		file.close()
	if error!="": printerr(error)
	else: print("REFLECTION_SHOWCASE ",JSON.stringify(report))
	quit(0 if error=="" else 1)

func _mirror_pose(t: float) -> void:
	var center: Vector3=game.retreat.MIRROR_CENTER
	# Off-axis view separates the real courier from their reflected face.
	# Keep the whole frame in view while dollying toward the plane and back out.
	var approach:=smoothstep(0.0,0.59,t)
	var exit_ease:=smoothstep(0.66,1.0,t)
	var offset:=Vector3(1.44-0.58*approach+0.30*exit_ease,0.26+0.09*sin(PI*t),4.85-1.55*approach+0.68*exit_ease)
	camera.global_position=center+offset
	camera.look_at(center+Vector3(-0.03,-0.10,0),Vector3.UP)
	game.hero.animate(1.0/FPS,Vector3.ZERO,false,false,0.0)
	game.retreat.tick(1.0/FPS,game.hero.position,camera,true,false)

func _key(pressed: bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=KEY_W
	e.physical_keycode=KEY_W
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _ice_pose(i: int,t: float) -> void:
	# Follow the road markings to an actual ice patch, then tilt up to the facade.
	ice_player.rotation.y=deg_to_rad(8.+5.*smoothstep(0.0,0.35,t)-18.*smoothstep(0.54,1.0,t))
	camera.rotation.x=deg_to_rad(-18.-7.*smoothstep(0.0,0.28,t)+34.*smoothstep(0.43,0.96,t))
	if i==4: _key(true)
	if i==18: _key(false)
