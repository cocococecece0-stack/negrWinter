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
	game.command(KEY_M)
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
