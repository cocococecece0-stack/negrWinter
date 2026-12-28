extends SceneTree
## Full checkout only. Use --touch --atlas-test with a disposable user directory.
func _initialize():
	call_deferred("_run")

func _run():
	if not OS.get_cmdline_user_args().has("--atlas-test"):
		print("Atlas round trip requires --atlas-test --touch")
		quit(0)
		return
	assert(change_scene_to_file("res://native/main.tscn") == OK)
	await process_frame
	await process_frame
	var game = current_scene
	var pad = game.ui.touch
	var atlas: Vector2 = pad.buttons[0][0].get_center()
	assert(pad.buttons[0][1]==KEY_M)
	pad.simulate(1,atlas,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.relative = Vector2(0,96)
	drag.position = atlas+drag.relative
	pad.handle(drag)
	pad.simulate(1,atlas,false)
	assert(game.ui.menu=="" and pad.hands.is_empty())
	pad.press(KEY_M)
	assert(game.ui.menu == "map")
	game.ui.touch.press(KEY_8)
	await process_frame
	await process_frame
	assert(current_scene.has_node("Mission"))
	assert(current_scene.get_node("TouchControls").enabled)
	current_scene.call_deferred("return_to_city")
	await process_frame
	await process_frame
	assert(current_scene.has_method("enter_morozov"))
	current_scene.music.stop()
	current_scene.queue_free()
	await process_frame
	await process_frame
	await create_timer(.15).timeout
	print("PASS: touch atlas to Morozov and back")
	quit(0)
