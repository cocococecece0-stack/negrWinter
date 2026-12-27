extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/aurelia_profile.gd -- --touch
const VIEWS := [
	["exchange",Vector3(0,1,12),Vector3(28,23,-29),false,false],
	["storm",Vector3(0,1,-42),Vector3(1,4,-74),true,true],
	["aerial",Vector3(-32,101,40),Vector3(42,48,-45),false,false],
	["copper",Vector3(394,1,4),Vector3(429,10,-29),false,false],
	["cafe",Vector3(371,1,25),Vector3(379,2,31),true,true],
	["gallery",Vector3(429,1,24),Vector3(429,2,32),true,false],
	["garden",Vector3(0,5,410),Vector3(29,26,371),false,false],
	["cape",Vector3(390,42,432),Vector3(429,69,371),true,false],
]


func _initialize():
	call_deferred("_run")

func _run():
	if DisplayServer.get_name()=="headless":
		push_error("city_profile requires a graphics device")
		quit(2)
		return
	seed(7231)
	var output := OS.get_environment("CAPTURE_OUT")
	if output.is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(output)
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
	demo.transit.toggle()
	demo.transit.choose(8)
	if demo.transit.opened or not demo.districts.aurelia:
		push_error("Unreachable Aurelia")
		quit(1)
		return
	demo.player.set_physics_process(false)
	var home: Vector3 = demo.districts.point(8)
	var chapter = demo.districts.chapter
	for view in VIEWS:
		chapter.lighting(view[3],false)
		chapter.set_rain(view[4],false)
		demo.player.position = home+view[1]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+view[2])
		for i in 20: await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img.is_empty() or img.save_png(output.path_join(view[0]+".png")) != OK:
			push_error("Screenshot failed "+view[0])
			quit(3)
			return
		print("QA VIEW ",view[0]," ",img.get_size())
	# Base versions have no midday control. Exercise the new lighting at
	# the same cape coordinates after recording the eight comparable views.
	if chapter.has_method("cycle_time"):
		chapter.cycle_time()
		for i in 12: await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img.is_empty() or img.save_png(output.path_join("cape-day.png")) != OK:
			push_error("Screenshot failed cape-day")
			quit(3)
			return
		print("QA VIEW cape-day ",img.get_size())
	print("AURELIA QA PASS")
	quit(0)
