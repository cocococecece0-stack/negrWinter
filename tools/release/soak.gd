extends SceneTree
const Stats = preload("stats.gd")
const MAIL := "interior_v1/morozov/entrance/0"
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
	game.travel(0)
	var pad = game.ui.touch
	pad.update_state()
	pad.press(KEY_E)
	for i in 80: await physics_frame
	assert(game.car.occupied and pad.driving)
	pad.press(KEY_C)
	assert(game.car.cockpit)
	var parked: Vector3 = game.car.position
	for b in pad.buttons:
		if b[1]==pad.GAS: pad.simulate(1,b[0].get_center(),true)
	for i in 24: await physics_frame
	pad.simulate(1,Vector2.ZERO,false)
	assert(parked.distance_to(game.car.position)>.1)
	game.command(KEY_F5)
	print("CABIN ",parked," -> ",game.car.position)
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
			Stats.sample("lap%d-zone%d"%[lap,zone])
			print("SOAK,",lap,",",zone,",",Engine.get_physics_frames()-begin,",",get_node_count(),",",
				Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),",",
				Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),",",OS.get_static_memory_usage(),",",
				FileAccess.get_file_as_bytes(demo.world._save_path()).size(),",",moved,",",changes)
	assert(Engine.get_physics_frames()-begin>=36000 and moved>1000. and changes>50)
	await interior(demo)
	var original := FileAccess.get_file_as_bytes(demo.world._save_path())
	var slot: String = demo.save_slot
	demo.queue_free()
	for tick in 8: await process_frame
	Stats.sample("unload0")
	# PR104 selects the sector slot before _ready(), not via a six-slot UI.
	var other = await reopen("qa_neighbor")
	assert(not other.world.states.has(MAIL))
	other.world.progress["neighbor"] = true
	assert(other.world.save_world())
	other.queue_free()
	for tick in 8: await process_frame
	Stats.sample("unload1")
	var restored = await reopen(slot)
	assert(not restored.world.progress.has("neighbor"))
	assert(restored.world.states[MAIL].active)
	assert(restored.get_node("TouchControls").overlay.book.record(0).read)
	print("INTERIOR_RELOAD checkpoint=",restored.player.position," source_bytes=",original.size())
	assert(restored.world.rewind_object(MAIL))
	assert(not restored.world.states[MAIL].get("active",false))
	assert(restored.get_node("TouchControls").overlay.book.record(0).read)
	restored.queue_free()
	for tick in 8: await process_frame
	Stats.sample("unload2")
	print("PASS 1200s of expedition physics, three city circuits, distance ",moved," transitions ",changes)
	quit()

func reopen(slot: String):
	var expedition = load("res://native/morozov_destructible_demo.tscn").instantiate()
	expedition.save_slot = slot
	root.add_child(expedition)
	current_scene = expedition
	for tick in 6: await process_frame
	return expedition

func interior(demo):
	assert(demo.districts.travel(0))
	var p = demo.player
	p.position = Vector3(0,1,-7.98)
	p.rotation = Vector3.ZERO
	p.velocity = Vector3.ZERO
	demo.districts.stream(p.position)
	for i in 15: await physics_frame
	for i in 90:
		if p.position.z>=-4.3: break
		p.touch_move = Vector2.DOWN
		await physics_frame
	p.touch_move = Vector2.ZERO
	for i in 4: await physics_frame
	assert(p.interior_world.inside and p.interior_world.zone=="morozov/entrance")
	var ui = demo.get_node("TouchControls").overlay
	ui.book.index = 0
	ui.book.advance(3,1)
	p.camera.look_at(Vector3(-1.31,1.19,-4.22))
	assert(p.interact_aimed() and demo.world.states[MAIL].active)
	demo.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(paused and ui.sheet=="PAUSE" and not demo.world.save_failed)
	demo.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	ui.close()
	assert(not paused and demo.world.save_world())
	print("INTERIOR_SAVED ",p.position)
