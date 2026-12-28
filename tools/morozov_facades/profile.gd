extends SceneTree
## Pass this script's absolute path to both the unmodified game and the PR.
## FACADE_OUT is optional. FACADE_FILTER selects comma-separated view prefixes.
## Run with a display, --fixed-fps 60 --disable-vsync and a fresh XDG_DATA_HOME.
const DISTRICTS := ["severny", "station", "foundry", "port", "campus", "tv", "chp", "airport"]
const EYE := [20., 15., 15., 19., 24., 40., 24., 18.]
const TARGET := [9., 7., 6., 7., 11., 21., 10., 6.]
var output := OS.get_environment("FACADE_OUT")
var filters := OS.get_environment("FACADE_FILTER").split(",", false)
var samples := 11
var warmup := 8
var count := 0
var demo

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("A rendering device is required for facade captures")
		quit(2)
		return
	if not output.is_empty() and DirAccess.make_dir_recursive_absolute(output)!=OK:
		push_error("Cannot create capture directory")
		quit(2)
		return
	if OS.has_environment("FACADE_SAMPLES"):
		samples = clampi(int(OS.get_environment("FACADE_SAMPLES")), 1, 120)
	if OS.has_environment("FACADE_WARMUP"):
		warmup = clampi(int(OS.get_environment("FACADE_WARMUP")), 2, 60)
	seed(8831)
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	for id in DISTRICTS.size():
		if not demo.districts.travel(id):
			push_error("Cannot reach district %d" % id)
			quit(1)
			return
		demo.player.set_physics_process(false)
		var home: Vector3 = demo.districts.point(id)
		# The negative X, positive Z lot exists even at the port and airport.
		# Include ordinary residential streets away from the three PR51 overrides.
		var lot := home + Vector3(100 * ((id % 3) - 1), 0, 100 if id!=0 else -100)
		for mode in [0, 1]:
			var prefix := "%02d_%s_" % [id, DISTRICTS[id]]
			var light := "night" if mode else "blue"
			await _capture(prefix+"near_"+light, mode, lot+Vector3(-13.6,1.0,22.1), lot+Vector3(-20,3.15,28.7))
			await _capture(prefix+"far_"+light, mode, lot+Vector3(11,EYE[id],-9), lot+Vector3(-28,TARGET[id],31))
		if id==0:
			await _capture("north_14", 0, Vector3(-20.1,1,37.8), Vector3(-24.7,1.85,35.3))
			await _capture("north_16", 0, Vector3(-11.5,1.05,63), Vector3(-17.5,4.1,69.4))
			await _capture("north_17", 1, Vector3(9.8,1.05,76), Vector3(18.6,5.5,70))
			await _capture("north_avenue", 0, Vector3(7.85,1.02,86), Vector3(-1,5.3,55))
	if count==0:
		push_error("No matching facade views")
		quit(1)
		return
	print("FACADE_PROFILE_PASS ",count)
	demo.free()
	quit()

func _capture(label: String, mode: int, pos: Vector3, target: Vector3):
	if not filters.is_empty():
		var wanted := false
		for prefix in filters:
			if label.begins_with(prefix): wanted = true
		if not wanted: return
	demo.get_node("Weather").set_weather(mode)
	demo.player.position = pos
	demo.player.rotation = Vector3.ZERO
	demo.districts.stream(pos)
	var camera: Camera3D = demo.player.camera
	camera.look_at(target)
	for i in warmup: await RenderingServer.frame_post_draw
	var intervals := PackedFloat64Array()
	for i in samples:
		var start := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		intervals.append((Time.get_ticks_usec()-start)/1000.)
	var vis := Viewport.RENDER_INFO_TYPE_VISIBLE
	var sh := Viewport.RENDER_INFO_TYPE_SHADOW
	var prim := Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME
	var record := {
		"view": label, "district": demo.districts.district, "weather": mode,
		"eye": str(camera.global_position), "target": str(target), "fov": camera.fov,
		"renderer": RenderingServer.get_current_rendering_method(), "resolution": str(root.size),
		"gpu": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info().string,
		"mobile": demo.districts.fronts.winter.mobile, "warmup": warmup,
		"draws": root.get_render_info(vis,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": root.get_render_info(vis,prim), "shadow": root.get_render_info(sh,prim),
		"static_bytes": OS.get_static_memory_usage(),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"frame_ms": intervals,
	}
	print("FACADE_SAMPLE ",JSON.stringify(record))
	if not output.is_empty():
		var path := output.path_join(label+".png")
		if root.get_texture().get_image().save_png(path)!=OK:
			push_error("Capture failed: "+path)
			quit(3)
			return
	count += 1
