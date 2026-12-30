extends SceneTree
const Sites = preload("res://native/world/details/sites.gd")
var args := OS.get_cmdline_user_args()
var demo
var city
var live
var camera: Camera3D
func _initialize(): call_deferred("go")
func start():
	var path := "res://native/morozov_destructible_demo.tscn" if "--bare" in args else "res://native/world/details/play.tscn"
	demo = load(path).instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_belfry":7,"noctis_imprint":3},true)
	camera = demo.player.camera
	live = demo.get_node_or_null("WorldDetail")
	if not "--bare" in args: assert(live)
	await process_frame
	await process_frame
func finish():
	demo.queue_free()
	await process_frame
	OS.delay_msec(125)
	for i in 4: await process_frame
	quit()
func visit(r: Array):
	assert(city.travel(r[1]))
	if r[1]==10: city.night_city.visit(int(r[0]=="archive"))
	if r[1]==8:
		city.chapter.lighting(r[0]=="cafe",false)
		city.chapter.set_rain(r[0]=="cafe",false)
	elif r[1]==9: city.line.sky.select(3 if r[0]=="canal" else 1)
	elif r[1]<8: demo.get_node("Weather").set_weather(int(r[1]==2))
	demo.player.set_physics_process(false)
	demo.player.rotation=Vector3.ZERO
	demo.player.position=r[2]-camera.position
	if r.size()==4: city.stream(demo.player.position)
	else: city.country.tick(.016)
	camera.fov=68
	camera.look_at(r[3])
func go():
	await start()
	for key in ["TouchControls","MissionHUD"]: demo.get_node(key).hide()
	demo.player.viewmodel.hide()
	print("CONFIG ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",root.size)
	for r in Sites.ROWS:
		if not ("--all" in args or r[0] in args): continue
		visit(r)
		for j in 35: await process_frame
		var samples := []
		var result := {}
		for i in 12:
			var start_us := Time.get_ticks_usec()
			await process_frame
			RenderingServer.force_draw()
			if i<4: continue
			samples.append((Time.get_ticks_usec()-start_us)*.001)
			if i==9:
				result = {"id":r[0],"calls":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
					"primitives":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
					"video":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
					"memory":OS.get_static_memory_usage(),"rigs":demo.find_children("*","Skeleton3D",true,false).size()}
				if live: result.merge(live.metrics())
		samples.sort()
		result["ms"]=(samples[3]+samples[4])*.5
		result["p95"]=samples.back()
		print("BENCH ",JSON.stringify(result))
		var out:=OS.get_environment("V4_CAPTURES")
		if out!="" and DisplayServer.get_name()!="headless": assert(root.get_texture().get_image().save_png(out.path_join(r[0]+".png"))==OK)
	await finish()
