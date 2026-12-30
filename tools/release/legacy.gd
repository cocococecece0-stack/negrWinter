extends SceneTree
## The writer runs in a separate project containing only the historical
## project.godot and serializer fetched from the selected commit.
func _initialize(): call_deferred("run")

func run():
	var args := OS.get_cmdline_user_args()
	if not args.has("--legacy-fixture") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var marker := args[-1]
	if args.has("--write"):
		var state = load("res://native/world_state.gd").new()
		root.add_child(state)
		assert(not FileAccess.file_exists(state._save_path()))
		state.progress={"stage":3,"completed":true,"relays":255,"aurelia_stage":3,
			"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,
			"noctis_belfry":7,"noctis_streets":7,"noctis_imprint":1,"release_fixture":marker}
		assert(state.save_world())
		print("PASS historical writer ",marker)
		quit()
		return
	root.disable_3d = true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 4: await process_frame
	var game = current_scene
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	for i in 6: await process_frame
	var demo = current_scene
	var city = demo.districts
	assert(demo.world.progress.release_fixture==marker and demo.mission.completed and city.signals==255)
	demo.get_node("MissionHUD").explore()
	for zone in [0,8,9,10,0]:
		demo.transit.toggle()
		assert(demo.transit.opened)
		demo.transit.choose(zone)
		assert(not demo.transit.opened and demo.player.is_physics_processing())
		for tick in 30:
			await physics_frame
			if tick>=5 and demo.player.is_on_floor(): break
		print("RESTORE ",zone," ",demo.player.position," grounded ",demo.player.is_on_floor())
		assert(city.district==zone and demo.player.is_on_floor())
		assert(demo.world.save_world())
	assert(demo.world.load_world() and demo.world.progress.release_fixture==marker)
	demo.queue_free()
	for tick in 8: await process_frame
	print("PASS legacy via title, all cities, rewrite and reload ",marker)
	quit()
