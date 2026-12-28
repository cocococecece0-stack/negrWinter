extends SceneTree
## Use the same file as an external --script on both trees. The first
## two views and 03-foundry match the earlier flyovers. 03-bakery
## faces the signed bakery on the west side of the station approach.
const REFERENCE := [
	["01-snow",0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6),0],
	["02-tower",5,Vector3(-7,11,-11),Vector3(-26,27,-29),1],
	["03-bakery",1,Vector3(-4.9,1.02,48),Vector3(-10,1.4,31),1],
	["03-foundry",2,Vector3(-4.8,.95,48),Vector3(-7,.45,32),1],
]
const STREET := [
	["north",0,Vector3(-5.5,.95,27),Vector3(-7.2,.4,41),0],
	["station",1,Vector3(5.5,.95,31),Vector3(7.8,.4,15),0],
	["foundry",2,Vector3(-4.8,.95,48),Vector3(-7,.45,32),0],
	["port",3,Vector3(4.3,.95,21),Vector3(7.,.33,39),0],
	["academy",4,Vector3(-5.9,.95,41),Vector3(-6.9,.55,24),0],
	["tv",5,Vector3(6.1,.95,41),Vector3(7.6,.1,25),0],
	["plant",6,Vector3(-5.4,.95,26),Vector3(-7.6,.48,43),0],
	["airfield",7,Vector3(4.7,.95,44),Vector3(7.8,.2,27),0],
]
const CLOSE := [
	["ice",3,Vector3(2.6,.95,29),Vector3(3.8,-.08,26.2),0],
	["walkway",1,Vector3(-9.1,.95,39),Vector3(-10.3,-.08,36),0],
	["pine",0,Vector3(-7,.95,15),Vector3(-10.6,2.1,8),0],
	["auto",0,Vector3(-.7,1.04,18.5),Vector3(-3,.04,16),0],
	["masonry",2,Vector3(-8.5,.95,33),Vector3(-18,3.3,30),1],
	["blizzard",6,Vector3(6.8,.95,37),Vector3(7.4,.37,23),2]
]
var samples_per_view := 21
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
	var views := REFERENCE.duplicate()
	if OS.get_environment("WINTER_APPROACH")=="1":
		for i in 5:
			var shift := Vector3(-.18*i,0.,-.83*i)
			views.append(["lamp%d"%i,1,REFERENCE[2][2]+shift,REFERENCE[2][3]+shift,1])
	for street in STREET:
		for mode in [0,1]:
			var shot: Array = street.duplicate()
			shot[0] += "-night" if mode else "-day"
			shot[4] = mode
			views.append(shot)
	views.append_array(CLOSE)
	if OS.get_environment("WINTER_QUICK")=="1": samples_per_view = 3
	print("PROFILE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," n=",samples_per_view)
	for view in views:
		if OS.get_environment("WINTER_ONLY") and not view[0] in OS.get_environment("WINTER_ONLY").split(","): continue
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
		for i in (4 if samples_per_view==3 else 10): await RenderingServer.frame_post_draw
		var samples := PackedFloat64Array()
		for i in samples_per_view:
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
			" median_ms=",samples[samples_per_view>>1]," p95_ms=",samples[ceili(.95*samples_per_view)-1],
			" banks=",instances,
			" texture_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,.1),
			" buffer_MiB=",snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)/1048576.,.1))
		var out := OS.get_environment("WINTER_CAPTURES")
		if not out.is_empty():
			var frame := root.get_texture().get_image()
			var thumb := frame.duplicate() as Image
			thumb.resize(24,16)
			var mean := 0.
			for x in 24:
				for y in 16: mean+=thumb.get_pixel(x,y).get_luminance()/384.
			if mean<.003 or mean>.997:
				push_error("Blank scene "+view[0])
				quit(2)
				return
			var result := frame.save_png(out.path_join(view[0]+".png")) if OS.get_environment("WINTER_PNG")=="1" else frame.save_jpg(out.path_join(view[0]+".jpg"),.94)
			if result != OK:
				quit(3)
				return
			var frames := int(OS.get_environment("WINTER_DOLLY"))
			if frames>0:
				var path := out.path_join(view[0])
				DirAccess.make_dir_recursive_absolute(path)
				for step in frames:
					var t := float(step)/maxi(1,frames-1)
					var offset := Vector3(-.67*t,.027*sin(t*TAU*2.),-4.3*t)
					if view[0]=="02-tower": offset = Vector3(-5.2*t,.0,1.7*t)
					if view[0]=="03-bakery": offset = Vector3(-1.23*t,0.,-4.23*t)
					demo.player.position = home+view[2]+offset
					demo.districts.stream(demo.player.position)
					demo.player.camera.look_at(home+view[3]+offset*.43)
					await RenderingServer.frame_post_draw
					if root.get_texture().get_image().save_png(path.path_join("%04d.png"%step))!=OK:
						quit(3)
						return
	if OS.get_environment("WINTER_WALK")=="1":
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
			if i%16==0:
				var path := OS.get_environment("WINTER_CAPTURES").path_join("walk%02d.jpg" % i)
				if root.get_texture().get_image().save_jpg(path,.90)!=OK:
					quit(3)
					return
		demo.player.touch_move = Vector2.ZERO
		var walked := start.distance_to(demo.player.position)
		print("walk metres=",walked)
		if walked<7.9 or walked>8.1:
			quit(4)
			return
	quit(0)
