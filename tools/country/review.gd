extends "res://tools/playability/cases.gd"
const G=preload("res://native/country/geo.gd")
var cam:Camera3D
# Matched to QA PR107, no video. Launch only in a disposable Godot user directory.
func shot(label:String):
	print("STEP ",label)
	if OS.get_environment("COUNTRY_FILTER") and not label.left(2) in OS.get_environment("COUNTRY_FILTER").split(","): return
	var samples:=3
	if OS.get_environment("COUNTRY_SHOTS")!="": samples=clampi(int(OS.get_environment("COUNTRY_SHOTS")),1,9)
	var dt:=[]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	root.disable_3d=false
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	for i in samples:
		var tic:=Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		dt.append((Time.get_ticks_usec()-tic)*.001)
	dt.sort()
	var w=city.country
	print("ART ",label," ",root.size," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," ",snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1)," ",snappedf(dt[dt.size()/2],.1)," ",snappedf(dt[-1],.1)," ",w.cells.size()," ",w.flora.trees," ",w.peak)
	print("PARTS ",label," CPU/GPU ms ",RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),"/",RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())," static MiB ",snappedf(OS.get_static_memory_usage()/1048576.,.1)," draws ",samples)
	if OS.get_environment("COUNTRY_REVIEW")!="":
		root.get_texture().get_image().save_jpg(OS.get_environment("COUNTRY_REVIEW").path_join(label+".jpg"),.94)
func view(name:String,at:Vector3,eye:Vector3,look:Vector3):
	if OS.get_environment("COUNTRY_FILTER") and not name.left(2) in OS.get_environment("COUNTRY_FILTER").split(","): return
	var w=city.country
	print("VIEW ",name)
	root.disable_3d=true
	p.position=at-G.SHIFT[w.frame]
	p.velocity=Vector3.ZERO
	for i in 2: await physics_frame
	# Drain the real generation queue without burning GPU frames on the previous camera.
	for i in 2000:
		w.load_around(w.current(),Vector3.ZERO)
		if w.queue.is_empty() and w.jobs.is_empty(): break
		OS.delay_msec(2)
	w.flora.last=Vector2.INF
	w.load_around(w.current(),Vector3.ZERO)
	await physics_frame
	var shift:Vector3=G.SHIFT[w.frame]
	cam.global_position=eye-shift
	cam.look_at(look-shift,Vector3.UP)
	cam.make_current()
	await shot(name)
	print("LOCATION ",name," weather ",demo.get_node("Weather").mode," pc=",w.pc," frame ",w.frame," cells ",w.cells.size()," origin ",w.current())
	p.camera.make_current()
func run():
	assert("--disposable" in OS.get_cmdline_user_args())
	root.disable_3d=true
	demo=load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	p=demo.player
	city=demo.districts
	pad=demo.get_node("TouchControls")
	hud=pad.overlay
	book=hud.book
	demo.mission._set_stage(3)
	p.position=Vector3(0,1,19)
	demo.mission._process(.016)
	demo.transit.toggle()
	demo.transit.choose(0)
	await frames(1)
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	G.prepare()
	match OS.get_environment("COUNTRY_SUN"):
		"evening": demo.get_node("Weather").set_weather(1)
		"blizzard": demo.get_node("Weather").set_weather(2)
	if OS.get_environment("COUNTRY_FILTER")=="" or "01" in OS.get_environment("COUNTRY_FILTER").split(",") or "02" in OS.get_environment("COUNTRY_FILTER").split(","):
		hud.open("ATLAS")
		hud.atlas.fit(hud)
		hud.queue_redraw()
		await shot("01-world-atlas")
		hud.atlas.board.yaw=.30
		hud.atlas.board.pitch=53.
		hud.queue_redraw()
		await shot("02-world-atlas-angle")
		hud.close()
		await frames(1)
	cam=Camera3D.new()
	cam.far=1500.
	cam.fov=64.
	demo.add_child(cam)
	await view("03-village",Vector3(-1234,-5,6232),Vector3(-1258,6,6208),Vector3(-1210,-1,6250))
	await view("04-lighthouse",Vector3(1054,-22,8180),Vector3(1017,-5,8135),Vector3(1059,-4,8180))
	await view("05-radar",Vector3(5988,219,4090),Vector3(5943,235,4054),Vector3(5990,232,4090))
	await view("06-delta",Vector3(180,-30,7160),Vector3(150,-10,7120),Vector3(180,-25,7180))
	await view("07-canyon",Vector3(5730,8,2620),Vector3(5720,32,2580),Vector3(5840,21,2730))
	var pt:Vector3=G.tracks[0][G.tracks[0].size()/2]
	await view("08-bridge",pt+Vector3.UP,pt+Vector3(-20,12,-27),pt+Vector3(0,0,100))
	var trees:=G.tracks[7][26]
	await view("09-pines",trees+Vector3.UP,trees+Vector3.UP*1.65,G.tracks[7][35]+Vector3.UP*1.6)
	var ledge:=G.tracks[3][610]
	await view("10-pass",ledge+Vector3.UP,ledge+Vector3(0,2,0),G.tracks[3][620]+Vector3.UP*2.)
	await view("11-courtyard",Vector3(-1234,-5,6248),Vector3(-1234,-4.39,6248),Vector3(-1234,-4.1,6232))
	await view("12-landing",Vector3(169,-30,7160),Vector3(169,-29.46,7160),Vector3(150,-30,7160))
	await view("13-inlet",Vector3(1045,-22,8180),Vector3(1045,-21.4,8180),Vector3(1085,-20,8177))
	var joint:=G.tracks[0][53]
	await view("14-abutment",joint+Vector3.UP,joint+Vector3.UP*1.67,G.tracks[0][70]+Vector3.UP)
	await view("15-watershed",Vector3(5746,8,2636),Vector3(5693,163,2455),Vector3(5802,51,3020))
	demo.queue_free()
	await frames()
	quit()
