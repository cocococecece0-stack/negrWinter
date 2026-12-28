extends SceneTree
## Run this same file against base and head. Pass -- --touch and optionally
## set GROUND_CAPTURES to an existing directory for unmodified viewport PNGs.
const VIEWS := [
	["north",0,Vector3(-5.5,.95,27),Vector3(-7.2,.4,41),0],
	["station",1,Vector3(5.5,.95,31),Vector3(7.8,.4,15),0],
	["foundry",2,Vector3(-4.8,.95,48),Vector3(-7,.45,32),0],
	["port",3,Vector3(4.3,.95,21),Vector3(7.,.33,39),0],
	["academy",4,Vector3(-5.9,.95,41),Vector3(-6.9,.55,24),0],
	["tv",5,Vector3(6.1,.95,41),Vector3(7.6,.1,25),0],
	["plant",6,Vector3(-5.4,.95,26),Vector3(-7.6,.48,43),0],
	["airfield",7,Vector3(4.7,.95,44),Vector3(7.8,.2,27),0],
	["ice",3,Vector3(2.6,.95,29),Vector3(3.8,-.08,26.2),0],
	["snow",4,Vector3(13.4,.95,16),Vector3(13.1,-.08,19),0],
	["paving",1,Vector3(-9.1,.95,39),Vector3(-10.3,-.08,36),0],
	["gallery",0,Vector3(-8.4,.95,54),Vector3(-9.65,-.08,58),0],
	["footprints",4,Vector3(10.8,.95,23.2),Vector3(11.,-.09,22.6),0],
	["kerb",6,Vector3(-6.2,.95,42),Vector3(-7.65,.02,39),0],
	["night",2,Vector3(4.4,.95,32),Vector3(5.5,.7,17),1],
	["snowfall",6,Vector3(6.8,.95,37),Vector3(7.4,.37,23),2],
	["crossing",5,Vector3(14,.95,3.4),Vector3(-1,.35,2.6),0],
	["courtyard",0,Vector3(2.3,.95,16),Vector3(3.7,.33,8),0]
]
const SAMPLES := 15

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("morozov_ground_profile requires a graphics device")
		quit(2)
		return
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	for view in VIEWS:
		if OS.get_environment("GROUND_ONLY") and not view[0] in OS.get_environment("GROUND_ONLY").split(","): continue
		if not demo.districts.active or demo.districts.district != view[1]:
			demo.transit.toggle()
			demo.transit.choose(view[1])
		assert(demo.districts.district == view[1] and not demo.transit.opened)
		demo.player.set_physics_process(false)
		demo.get_node("Weather").set_weather(view[4])
		var home: Vector3 = demo.districts.point(view[1])
		demo.player.position = home+view[2]
		demo.player.rotation = Vector3.ZERO
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+view[3])
		for i in 10: await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in SAMPLES:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.)
		samples.sort()
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		var bank := demo.districts.get_node_or_null("MorozovSnowBanks") as MultiMeshInstance3D
		var instances := bank.multimesh.visible_instance_count if bank else 0
		print(view[0]," ",root.size,
			" draws=",root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" shadow=",root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" static_MiB=",snapped(OS.get_static_memory_usage()/1048576.,.1),
			" video_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			" median_ms=",samples[SAMPLES>>1]," p95_ms=",samples[ceili(.95*SAMPLES)-1],
			" banks=",instances,
			" texture_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,.1),
			" buffer_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)/1048576.,.1))
		var out := OS.get_environment("GROUND_CAPTURES")
		if not out.is_empty():
			var result := root.get_texture().get_image().save_png(out.path_join(view[0]+".png"))
			if result != OK:
				quit(3)
				return
	if OS.get_environment("GROUND_WALK")=="1":
		demo.transit.toggle()
		demo.transit.choose(3)
		demo.get_node("Weather").set_weather(0)
		var start: Vector3 = demo.districts.point(3)+Vector3(4.25,.95,44)
		demo.player.position = start
		demo.player.rotation = Vector3.ZERO
		demo.player.camera.rotation = Vector3(-.28,0,0)
		demo.player.set_physics_process(true)
		demo.player.touch_move = Vector2(0,-1)
		for i in 96:
			await RenderingServer.frame_post_draw
			if i%4==0:
				var path := OS.get_environment("GROUND_CAPTURES").path_join("walk%02d.png" % i)
				if root.get_texture().get_image().save_png(path)!=OK:
					quit(3)
					return
		demo.player.touch_move = Vector2.ZERO
		var walked := start.distance_to(demo.player.position)
		print("walk metres=",walked)
		if walked<7.9 or walked>8.1:
			quit(4)
			return
	quit(0)
