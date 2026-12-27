extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/city_profile.gd -- --touch
const VIEWS := [
	["entry",0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6)],
	["brick",1,Vector3(-11,1.1,14),Vector3(-26,6,25)],
	["bench",0,Vector3(15.1,1.,7.1),Vector3(16.65,1.2,2.53)],
	["copper",8,Vector3(394,1,4),Vector3(429,10,-29)],
	["cafe",8,Vector3(371,1,25),Vector3(379,2,31)],
	["bridge",9,Vector3(0,1,3),Vector3(0,4,20)],
	["quay",9,Vector3(37,2,12),Vector3(-3,5,16)],
]
const WINTER := [
	["entry",0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6),0],
	["brick",1,Vector3(-11,1.1,14),Vector3(-26,6,25),0],
	["mill",2,Vector3(-4,4,-10),Vector3(-28,9,-28),2],
	["stop",4,Vector3(-4,1.1,29),Vector3(-12,2.2,32),1],
	["tower",5,Vector3(-7,11,-11),Vector3(-26,27,-29),0],
	["spire",5,Vector3(0,1.1,38),Vector3(12,24,12),1],
	["shop",0,Vector3(15.4,1.,-1.32),Vector3(14.86,1.27,-6.45),0],
	["bench",0,Vector3(15.1,1.,7.1),Vector3(16.65,1.2,2.53),1],
]
const SAMPLES := 31

func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("city_profile requires a graphics device")
		quit(2)
		return
	seed(20261227)
	var out := OS.get_environment("CAPTURE_OUT")
	assert(not out.is_empty())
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
	var winter := OS.get_cmdline_user_args().has("--winter-profile")
	for view in (WINTER if winter else VIEWS):
		demo.transit.toggle()
		demo.transit.choose(view[1])
		if demo.transit.opened or demo.districts.district!=view[1]:
			push_error("Unreachable camera " + view[0])
			quit(1)
			return
		demo.player.set_physics_process(false)
		if winter: demo.get_node("Weather").set_weather(view[4])
		if view[0]=="cafe":
			demo.districts.chapter.lighting(true,false)
			demo.districts.chapter.set_rain(true,false)
		var home: Vector3 = demo.districts.point(view[1])
		demo.player.position = home+view[2]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+view[3])
		for i in 12: await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := out.path_join(view[0]+".png")
		var err := img.save_png(path)
		if err != OK:
			push_error("Failed PNG: "+path)
			quit(1)
			return
		print("CAPTURE ",view[0]," ",img.get_size())
	print("PHOTO QA PASS")
	quit(0)
