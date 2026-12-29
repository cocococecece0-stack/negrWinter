extends SceneTree
## Use this same external script on both imported worktrees. No image readback.
const Views = preload("views.gd")
var demo
var city
var render := DisplayServer.get_name()!="headless"
var args := OS.get_cmdline_user_args()
var samples := 12
var last := 0
var physics_us := 0
var start_tick := 0

func _initialize():
	call_deferred("_run")

func _physics_start():
	start_tick = Time.get_ticks_usec()

func _tick():
	if start_tick>0: physics_us = Time.get_ticks_usec()-start_tick

func _run():
	if not render: root.disable_3d = true
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	physics_frame.connect(_physics_start)
	process_frame.connect(_tick)
	print("CONFIG ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name(),
		" ",RenderingServer.get_current_rendering_method()," ",root.size," ",root.scaling_3d_scale," ",root.msaa_3d)
	var checked := 0
	for view in Views.POINTS:
		if not args.has("--all") and not args.has(view[0]): continue
		await _view(view)
		checked += 1
	assert(checked>0)
	demo.free()
	for i in 3: await process_frame
	print("ROUTE_PASS ",checked)
	quit()

func _view(v):
	var t0 := Time.get_ticks_usec()
	if not city.active or city.district!=v[1]:
		var ok: bool = city.travel(v[1])
		assert(ok)
	var home: Vector3 = city.point(v[1])
	if v[1]==10:
		city.night_city.visit(v[4])
		home = city.night_city.HUB
	elif v[1]==9:
		city.line.sky.select(v[4])
	elif v[1]==8:
		city.chapter.lighting(v[4]!=0,false)
		city.chapter.set_rain(v[4]==2,false)
	else:
		demo.get_node("Weather").set_weather(v[4])
	demo.player.set_physics_process(false)
	var cam: Camera3D = demo.player.camera
	demo.player.rotation = Vector3.ZERO
	demo.player.position = home+v[2]-cam.position
	cam.fov = 68.
	var stream_start := Time.get_ticks_usec()
	city.stream(demo.player.position)
	var stream_us := Time.get_ticks_usec()-stream_start
	cam.look_at(home+v[3])
	var prepare_us := Time.get_ticks_usec()-t0
	# Let streaming and draw submission settle before sampling.
	for frame in (16 if render else 28):
		if render: await RenderingServer.frame_post_draw
		else: await process_frame
	last = Time.get_ticks_usec()
	var stats := {"ms":[],"physics_us":[],"draws":[],"primitives":[],"video_bytes":[],"process_us":[]}
	for frame in samples:
		if render: await RenderingServer.frame_post_draw
		else: await process_frame
		var now := Time.get_ticks_usec()
		stats.ms.append((now-last)*.001)
		last = now
		stats.physics_us.append(physics_us)
		stats.process_us.append(roundi(1e6*Performance.get_monitor(Performance.TIME_PROCESS)))
		stats.draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		stats.primitives.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		stats.video_bytes.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	var out := {"point":v[0],"tiles":city.tiles.size(),"clip":cam.far,"prepare_us":prepare_us,"stream_us":stream_us}
	for k in stats:
		var a: Array = stats[k]
		a.sort()
		out[k] = (a[5]+a[6])*.5
	out.p95 = stats.ms[ceili(.95*samples)-1]
	var horizon = city.get_node_or_null("Horizon")
	if horizon: out.merge(horizon.report())
	print("POINT ",JSON.stringify(out))
