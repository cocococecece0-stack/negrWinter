extends SceneTree
## Paired captures of the playable scene. Run this same file in both projects.
## Eye and target are metres relative to the canal, not player coordinates.
const HUB := Vector3(12000, 0, 0)
const VIEWS := [
	["lock_day", Vector3(16.25, 1.54, 9.05), Vector3(10, .35, -7), 2],
	["lock_night", Vector3(16.25, 1.54, 9.05), Vector3(10, .35, -7), 1],
	["lock_rain", Vector3(16.25, 1.54, 9.05), Vector3(10, .35, -7), 3],
	["waterline", Vector3(-20, .31, 6.6), Vector3(-25, -.59, -1), 0],
	["west_bridge", Vector3(-86, 1.04, -5), Vector3(-99, 1.05, 0), 2],
	["east_dock", Vector3(118, 1.55, -10.7), Vector3(125, .33, 5), 3],
	["quay", Vector3(-42, 1.65, -12), Vector3(-22, .4, -18), 0],
	["drain", Vector3(-19.5, .63, -17), Vector3(-23.1, -.09, -18.67), 3],
	["crossing", Vector3(.3, 1.55, -6), Vector3(-1.4, -.08, 2), 1],
	["market", Vector3(-37, 1.53, -21), Vector3(-25, .34, -22.7), 3],
	["pavers", Vector3(136, .77, 17.3), Vector3(134.5, -.08, 16.4), 2],
	["asphalt", Vector3(-98, .62, 123), Vector3(-97, -.09, 119), 3],
	["kerb", Vector3(106.6, .52, -172), Vector3(104.9, -.06, -174), 2],
	["junction", Vector3(206, 1.54, 194), Vector3(201, -.05, 204), 3],
	["tea_walk", Vector3(-40, 1.5, -298), Vector3(-28, .05, -301), 2],
	["timber", Vector3(-11, .83, -295.9), Vector3(-11, -.04, -293.3), 3],
	["lotus", Vector3(29, 1.56, -296.81), Vector3(31.1, 1.055, -294), 2],
	["freight", Vector3(17, 1.49, 300), Vector3(29, .13, 303.4), 2],
	["rails", Vector3(27, .46, 301.39), Vector3(31, -.047, 302.93), 3],
	["apron", Vector3(-9, 1.54, 300.55), Vector3(-23, .18, 302.45), 1],
]
const MODES := ["sunset", "night", "day", "rain"]
var demo
var folder := OS.get_environment("XH_OUTPUT")
var warmup := _number("XH_WARMUP", 18)
var count := _number("XH_SAMPLES", 25)

func _number(key: String, fallback: int) -> int:
	return maxi(1, int(OS.get_environment(key))) if OS.has_environment(key) else fallback

func _initialize():
	call_deferred("_run")

func _place(eye: Vector3, target: Vector3):
	var camera: Camera3D = demo.player.camera
	demo.player.position = HUB + eye - Vector3.UP * camera.position.y
	demo.districts.stream(demo.player.position)
	camera.look_at(HUB + target)

func _weather(mode: int):
	var sky = demo.districts.line.sky
	sky.select(mode)
	if mode == 3:
		# Use the same particle distribution and simulation time on each revision.
		sky.rain.use_fixed_seed = true
		sky.rain.seed = 93415
		# Fill the short-lived emitter before timed samples, even when
		# a camera has just streamed from the other end of the city.
		sky.rain.preprocess = sky.rain.lifetime
		sky.rain.restart(true)

func _save(label_name: String) -> bool:
	# Readback always happens outside the measurement loop.
	var pixels := root.get_texture().get_image()
	if pixels == null or pixels.is_empty():
		return false
	if folder and pixels.save_png(folder.path_join(label_name + ".png")) != OK:
		return false
	pixels.resize(32, 18, Image.INTERPOLATE_LANCZOS)
	var mean := 0.0
	for y in 18:
		for x in 32:
			mean += pixels.get_pixel(x, y).get_luminance() / 576.
	return mean > .005 and mean < .995

func _record(view: Array) -> bool:
	_weather(view[3])
	_place(view[1], view[2])
	for i in warmup:
		await RenderingServer.frame_post_draw
	var samples: Array[int] = []
	for i in count:
		var start := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		samples.append(Time.get_ticks_usec() - start)
	var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
	var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
	var draws := Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME
	var primitives := Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME
	var record := {
		"view": view[0], "weather": MODES[view[3]], "eye": str(view[1]), "target": str(view[2]),
		"draws": root.get_render_info(visible, draws), "primitives": root.get_render_info(visible, primitives),
		"shadow_draws": root.get_render_info(shadow, draws), "shadow_primitives": root.get_render_info(shadow, primitives),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"texture_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"buffer_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
		"static_bytes": OS.get_static_memory_usage(), "frame_us": samples,
	}
	if not _save(view[0]):
		return false
	print("XH_FRAME ", JSON.stringify(record))
	return true

func _travel() -> bool:
	# A lateral dolly shows parallax against the near bridge and the far bank.
	var frames := _number("XH_MOVIE", 96)
	for mode in [2, 1, 3]:
		_weather(mode)
		for i in range(-warmup, frames):
			var t := smoothstep(0., 1., float(i) / maxf(frames - 1, 1))
			_place(Vector3(12 + 10*t, .84 + .54*t, 7.9 - 2*t), Vector3(6 + 13*t, .18, -7))
			await RenderingServer.frame_post_draw
			if i >= 0 and not _save("%s_%04d" % [MODES[mode], i]):
				return false
	return true

func _run():
	if DisplayServer.get_name() == "headless" or (folder and DirAccess.make_dir_recursive_absolute(folder) != OK):
		push_error("Expected a graphics device and a writable XH_OUTPUT directory")
		quit(2)
		return
	seed(93415)
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3, "aurelia_ending":"send", "xinhai_canal":3, "xinhai_grid":7}, true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.transit.toggle()
	demo.transit.choose(9)
	if demo.transit.opened or not demo.districts.xinhai:
		push_error("Unreachable Xinhai")
		quit(1)
		return
	demo.player.set_physics_process(false)
	print("XH_CONTEXT ", JSON.stringify({
		"godot": Engine.get_version_info().string, "device": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "viewport": str(root.size),
		"mobile": demo.districts.Visual.mobile(), "quality": demo.districts.Visual.selected(),
		"scale": root.scaling_3d_scale, "msaa": root.msaa_3d, "warmup": warmup,
		"count": count, "fov": demo.player.camera.fov, "shadow_m": demo.weather_sun.directional_shadow_max_distance,
		"ssr": demo.weather_environment.environment.ssr_enabled, "rain_seed": 93415,
		"rain_prewarm": "one lifetime", "shadows": demo.weather_sun.shadow_enabled,
	}))
	var done := 0
	if OS.has_environment("XH_MOVIE"):
		if folder and await _travel():
			done = 1
	else:
		var selected := OS.get_environment("XH_VIEWS").split(",", false)
		for view in VIEWS:
			if not selected.is_empty() and not view[0] in selected:
				continue
			if not await _record(view):
				push_error("No valid capture at " + view[0])
				quit(3)
				return
			done += 1
	if done == 0:
		push_error("No views captured")
		quit(4)
		return
	print("PASS: Xinhai surface captures ", done)
	quit(0)
