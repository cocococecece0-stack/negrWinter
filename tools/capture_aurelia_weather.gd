extends SceneTree
# CI only: screenshot production Aurelia weather without changing the game or save.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/aurelia-weather"

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Display renderer required")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	await process_frame
	demo.districts.signals = 255
	if not demo.transit.opened:
		demo.transit.toggle()
	demo.transit.choose(8)
	demo.player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.player.viewmodel.hide()
	var chapter = demo.districts.chapter
	if not is_instance_valid(chapter):
		push_error("Aurelia entry failed")
		quit(2)
		return
	var origin: Vector3 = demo.districts.point(8)
	var shots := [
		["avenue", Vector3(1,1,-44), Vector3(1,14,-100)],
		["road", Vector3(1.7,.35,-38), Vector3(0,.03,-46)],
		["skybridge", Vector3(1,49,-103), Vector3(87,50,-103)],
		["gardens", Vector3(-8,2,320), Vector3(-33,5,330)]
	]
	for shot in shots:
		demo.player.position = origin + shot[1]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(origin + shot[2])
		for condition in [["dry-sunset",false,false], ["rain-sunset",false,true], ["rain-night",true,true]]:
			chapter.lighting(condition[1],false)
			chapter.set_rain(condition[2],false)
			for i in range(32):
				await process_frame
				await RenderingServer.frame_post_draw
			if chapter.raining != condition[2] or chapter.night != condition[1] or chapter.rain.emitting != condition[2]:
				push_error("Weather state did not match capture")
				quit(3)
				return
			var path: String = OUTPUT + "/" + String(shot[0]) + "-" + String(condition[0]) + ".png"
			if root.get_texture().get_image().save_png(path) != OK:
				push_error("Failed to capture " + path)
				quit(1)
				return
			print("AURELIA WEATHER FRAME ",path," rain=",chapter.raining," night=",chapter.night)
	print("AURELIA WEATHER CAPTURE PASS ",RenderingServer.get_current_rendering_method())
	quit(0)
