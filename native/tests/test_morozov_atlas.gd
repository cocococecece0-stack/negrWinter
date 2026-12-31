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
	if not game.music_paused: game.command(KEY_K)
	game.command(KEY_T)
	game.command(KEY_P)
	var day: bool = game.day
	var weather: int = game.weather
	var pad = game.ui.touch
	var minimaps:Array=pad.buttons.filter(func(b):return b[1]==KEY_M)
	assert(minimaps.size()==1 and minimaps[0][0].size.is_equal_approx(Vector2.ONE*pad.radar_radius()*2.))
	var atlas:Vector2=minimaps[0][0].get_center()
	assert(atlas.x<pad.size.x*.3 and atlas.y<pad.size.y*.4)
	pad.simulate(1,atlas,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.relative = Vector2(0,96)
	drag.position = atlas+drag.relative
	pad.handle(drag)
	pad.simulate(1,atlas,false)
	assert(game.ui.menu=="" and pad.hands.is_empty() and pad.atlas_presses.is_empty())
	pad.press(KEY_M)
	assert(game.ui.menu == "map")
	game.ui.touch.press(KEY_8)
	game.ui.touch.press(KEY_8)
	await process_frame
	await process_frame
	assert(current_scene.has_node("Mission"))
	assert(current_scene.get_node("TouchControls").enabled)
	current_scene.call_deferred("return_to_city")
	await process_frame
	await process_frame
	assert(current_scene.has_method("enter_morozov"))
	print("Atlas return ",current_scene.music_paused," day ",current_scene.day," weather ",current_scene.weather," expected ",day," ",weather)
	assert(current_scene.music_paused and current_scene.day==day and current_scene.weather==weather)
	var music_bus:=AudioServer.get_bus_index("Music")
	assert(music_bus>0 and AudioServer.is_bus_mute(music_bus))
	current_scene.command(KEY_K)
	assert(not current_scene.music_paused and not AudioServer.is_bus_mute(music_bus))
	current_scene.music.stop()
	current_scene.queue_free()
	await process_frame
	await process_frame
	await create_timer(.15).timeout
	print("PASS: touch atlas to Morozov and back")
	quit(0)
