extends SceneTree
## 36,000 actual physics steps with input, weather and 3 Atlas circuits.
## Use --headless --fixed-fps 30. This measures object lifetime, not GPU time.
func _initialize():
	Engine.physics_ticks_per_second=30
	call_deferred("run")

func run():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	root.disable_3d=true
	seed(9901)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 5: await process_frame
	var game = current_scene
	game.command(KEY_M)
	game.command(KEY_8)
	for i in 5: await process_frame
	var demo = current_scene
	var p = demo.player
	var city = demo.districts
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var begin := Engine.get_physics_frames()
	var moved := 0.
	var changes := 0
	for lap in 3:
		for zone in [0,1,2,3,4,5,6,7,8,9,10]:
			assert(city.travel(zone))
			if zone<8: demo.get_node("Weather").set_weather((lap+zone)%3)
			if zone==8: city.chapter.set_rain(true,false)
			if zone==9: city.line.set_sky(3)
			var ticks := 1200 if zone<8 else 800
			var last: Vector3 = p.position
			var prior: Vector2i = city.center
			p.rotation.y=0.
			for tick in ticks:
				p.touch_move = Vector2(0,1 if tick%240<120 else -1)
				if tick%300==0: p.toggle_view()
				await physics_frame
				assert(p.position.is_finite() and p.position.y > -5. and city.tiles.size()==25)
				moved += last.distance_to(p.position)
				last=p.position
				if prior!=city.center:
					changes+=1
					prior=city.center
			p.touch_move=Vector2.ZERO
			assert(demo.world.save_world() and demo.world.events.size()<=demo.world.history_limit)
			print("SOAK,",lap,",",zone,",",Engine.get_physics_frames()-begin,",",get_node_count(),",",
				Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),",",
				Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),",",OS.get_static_memory_usage(),",",
				FileAccess.get_file_as_bytes(demo.world._save_path()).size(),",",moved,",",changes)
	assert(Engine.get_physics_frames()-begin>=36000 and moved>1000. and changes>50)
	demo.queue_free()
	for tick in 6: await process_frame
	print("PASS 1200s of expedition physics, three city circuits, distance ",moved," transitions ",changes)
	quit()
