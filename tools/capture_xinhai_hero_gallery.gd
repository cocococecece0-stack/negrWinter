extends SceneTree
## Reproducible, non-interactive render samples with a transient save.
## Run with a real display and --disable-vsync --fixed-fps 60 --resolution 640x360
## --rendering-method mobile --script res://tools/xinhai_profile.gd -- --touch
const VIEWS := [
	["bridge",Vector3(0,1,3),Vector3(0,4,20)],
	["ferry",Vector3(21,2,13),Vector3(26,1,7)],
	["quay",Vector3(37,2,12),Vector3(-3,5,16)],
	["gallery",Vector3(26,1,27),Vector3(29,2,36)],
	["express",Vector3(8,2,21),Vector3(8,8,34)],
	["skyline",Vector3(60,76,86),Vector3(8,40,-30)],
	["gardens",Vector3(0,2,-300),Vector3(-21,7,-312)],
	["yard",Vector3(1,2,300),Vector3(24,6,307)],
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
	demo.transit.choose(9)
	if demo.transit.opened or not demo.districts.xinhai:
		push_error("Unreachable Xinhai")
		quit(1)
		return
	demo.player.set_physics_process(false)
	var home: Vector3 = demo.districts.point(9)
	for view in VIEWS:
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
	# Capture the four production sky presets.
	var line = demo.districts.line
	if line.has_method("set_sky"):
		demo.player.position = home+VIEWS[2][1]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(home+VIEWS[2][2])
		for mode in [1,2,3,0]:
			line.set_sky(mode)
			for i in 24: await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var label: String = ["quay-sunset","quay-night","quay-day","quay-rain"][mode]
			if img.is_empty() or img.save_png(output.path_join(label+".png")) != OK:
				push_error("Screenshot failed "+label)
				quit(3)
				return
			print("QA VIEW ",label," ",img.get_size())
	print("XINHAI QA PASS")
	quit(0)
