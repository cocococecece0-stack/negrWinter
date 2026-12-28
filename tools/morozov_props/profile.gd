extends SceneTree
## Use the same absolute script path on PR51 and the candidate. Positions
## are eye coordinates relative to the district centre, in metres.
const DAY := 3 # Lighting test only. The game's presets are 0, 1 and 2.
const VIEWS := [
	["01_yard",0,Vector3(-6.22,1.46,14.84),Vector3(-9.3,.86,12.97),0,54.],
	["02_living",0,Vector3(-15.89,1.53,-1.91),Vector3(-14.16,1.06,-5.58),1,62.],
	["03_workshop",0,Vector3(15.48,1.58,4.77),Vector3(16.88,1.26,2.36),0,55.],
	["04_severny",0,Vector3(-9.36,1.63,61.1),Vector3(-13.2,2.4,76.7),0,57.],
	["05_station",1,Vector3(6.05,1.62,29.83),Vector3(12,1.84,25.86),0,55.],
	["06_foundry",2,Vector3(15.4,1.65,18.22),Vector3(20,2.24,12),DAY,54.],
	["07_port",3,Vector3(17,1.62,-17.66),Vector3(24.3,2.39,-24.6),0,59.],
	["08_academy",4,Vector3(6.2,1.65,31.1),Vector3(13.4,3.44,14.8),DAY,51.],
	["09_telecentre",5,Vector3(5.21,1.59,25.62),Vector3(10.78,2.04,21.4),1,56.],
	["10_heat",6,Vector3(-9.59,1.57,37.29),Vector3(-12.56,1.45,35.69),0,59.],
	["11_airfield",7,Vector3(-1.3,2.3,47.6),Vector3(13.54,5.33,24.99),1,54.],
	["12_avenue",1,Vector3(-4.2,4.5,132),Vector3(3.36,3.8,56),0,43.],
]

func _initialize():
	call_deferred("_run")

# Controlled daylight for the two material inspections. Keep production
# weather, code and saved preferences untouched. Each set_weather resets it.
func _daylight(demo):
	var env: Environment = demo.weather_environment.environment
	env.ambient_light_color = Color("ccdef0")
	env.ambient_light_energy = .61
	demo.weather_sun.rotation_degrees = Vector3(-41,26,0)
	demo.weather_sun.light_color = Color("fff4df")
	demo.weather_sun.light_energy = 1.17

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("Captures require a renderer")
		quit(2)
		return
	var output := OS.get_environment("MOROZOV_CAPTURES")
	if output and DirAccess.make_dir_recursive_absolute(output)!=OK:
		quit(3)
		return
	var count := maxi(1,OS.get_environment("MOROZOV_SAMPLES").to_int()) if OS.has_environment("MOROZOV_SAMPLES") else 11
	var selected := OS.get_environment("MOROZOV_VIEWS").split(",",false)
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	var cam: Camera3D = demo.player.camera
	var taken := 0
	for view in VIEWS:
		if not selected.is_empty() and not selected.has(view[0]): continue
		var district: int = view[1]
		if not demo.districts.travel(district):
			quit(4)
			return
		demo.player.set_physics_process(false)
		var centre: Vector3 = demo.districts.point(district)
		demo.get_node("Weather").set_weather(0 if view[4]==DAY else view[4])
		if view[4]==DAY: _daylight(demo)
		demo.player.rotation = Vector3.ZERO
		demo.player.position = centre+view[2]-cam.position
		demo.districts.stream(demo.player.position)
		cam.fov = view[5]
		cam.look_at(centre+view[3])
		for i in 7: await RenderingServer.frame_post_draw
		var times := PackedFloat64Array()
		for i in count:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			times.append((Time.get_ticks_usec()-start)/1000.)
		times.sort()
		var visible := Viewport.RENDER_INFO_TYPE_VISIBLE
		var shadow := Viewport.RENDER_INFO_TYPE_SHADOW
		var info := {"view":view[0], "district":district, "lighting":"day_test" if view[4]==DAY else demo.get_node("Weather").NAMES[view[4]],
			"renderer":RenderingServer.get_current_rendering_method(), "adapter":RenderingServer.get_video_adapter_name(),
			"touch":OS.get_cmdline_user_args().has("--touch"), "size":str(root.size),
			"draws":root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"prim":root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			"shadow":root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			"static_MiB":snapped(OS.get_static_memory_usage()/1048576.,.1),
			"video_MiB":snapped(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,.1),
			"median_ms":times[count>>1], "p95_ms":times[ceili(.95*count)-1], "samples_ms":times}
		print("PROPS ",JSON.stringify(info))
		if output and root.get_texture().get_image().save_png(output.path_join(view[0]+".png"))!=OK:
			quit(5)
			return
		taken += 1
	demo.free()
	if taken==0 or (selected.is_empty() and taken!=VIEWS.size()):
		quit(6)
		return
	print("PROPS CAPTURE PASS ",taken)
	quit()
