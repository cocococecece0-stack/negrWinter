extends SceneTree
const Stats = preload("stats.gd")
const MAIL := "interior_v1/morozov/entrance/0"
## 36,000 actual physics steps followed by the same 12,000-step circuit hot.
## Use --headless --fixed-fps 30. This measures object lifetime, not GPU time.
func _initialize():
	Engine.physics_ticks_per_second=60 if OS.get_cmdline_user_args().has("--hz60") else 30
	call_deferred("run")

func run():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	root.disable_3d=true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	seed(9901)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 5: await process_frame
	var game = current_scene
	game.travel(0)
	var pad = game.ui.touch
	# Approach and door animation run in seconds. Keep input lengths equal at both rates.
	var factor := 2 if Engine.physics_ticks_per_second==60 else 1
	for occupied in [true,false,true,false,true]:
		pad.update_state()
		pad.press(KEY_E)
		game.command(KEY_E)
		assert(game.car.swinging and game.car.occupied==occupied)
		for tick in 80*factor: await physics_frame
		assert(not game.car.swinging and pad.driving==occupied and pad.hands.is_empty())
		pad.press(KEY_M)
		assert(game.ui.menu=="map")
		game.command(KEY_M)
		pad.update_state()
	print("DOOR 5 double presses, 5 atlas roundtrips")
	assert(game.car.occupied and pad.driving)
	pad.press(KEY_C)
	assert(game.car.cockpit)
	var parked: Vector3 = game.car.position
	for b in pad.buttons:
		if b[1]==pad.GAS: pad.simulate(1,b[0].get_center(),true)
	for i in 24*factor: await physics_frame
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
	if OS.get_cmdline_user_args().has("--edges"):
		var errors := await links(demo)
		demo.queue_free()
		for frame in 8: await process_frame
		if not errors: print("PASS district holds ",Engine.physics_ticks_per_second)
		quit(int(errors!=0))
		return
	var begin := Engine.get_physics_frames()
	var moved := 0.
	var changes := 0
	var released := 0
	var peak_queue := 0
	for lap in 4:
		for zone in [0,1,2,3,4,5,6,7,8,9,10]:
			var t0 := Time.get_ticks_usec()
			demo.transit.toggle()
			assert(demo.transit.opened)
			demo.transit.choose(zone)
			assert(not demo.transit.opened and city.district==zone and p.is_physics_processing())
			print("ATLAS,",lap,",",zone,",",Time.get_ticks_usec()-t0,",",city.horizon.pending.size())
			var resident: Dictionary = city.tiles.duplicate()
			var retired: Array[WeakRef] = []
			var evicted_at := -1
			var samples := PackedStringArray()
			var crossings := 0
			if zone<8: demo.get_node("Weather").set_weather((lap%3+zone)%3)
			if zone==8: city.chapter.set_rain(true,false)
			if zone==9: city.line.set_sky(3)
			var ticks := 1200 if zone<8 else 800
			var last: Vector3 = p.position
			var prior: Vector2i = city.center
			p.rotation.y=0.
			for tick in ticks:
				p.touch_move = Vector2(0,1 if tick%240<120 else -1)
				if tick%300==0: p.toggle_view()
				var started := Time.get_ticks_usec()
				await physics_frame
				var dt := Time.get_ticks_usec()-started
				samples.append(str(dt))
				peak_queue = maxi(peak_queue,city.horizon.pending.size())
				if evicted_at>=0 and tick-evicted_at>=2:
					for ref in retired:
						assert(ref.get_ref()==null,"tile survived two physics ticks")
						released+=1
					retired.clear()
					evicted_at = -1
				assert(p.position.is_finite() and p.position.y > -5. and city.tiles.size()==25)
				moved += last.distance_to(p.position)
				last=p.position
				if prior!=city.center:
					assert(retired.is_empty())
					for cell in resident:
						if not city.tiles.has(cell): retired.append(weakref(resident[cell]))
					assert(retired.size()==5)
					evicted_at = tick
					resident = city.tiles.duplicate()
					changes+=1
					crossings+=1
					prior=city.center
					print("SECTOR,",lap,",",zone,",",tick,",",dt,",",prior.x,",",prior.y,",",city.horizon.pending.size())
			p.touch_move=Vector2.ZERO
			assert(retired.is_empty() and (zone==10 or crossings>0))
			assert(city.horizon.pending.is_empty() and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
			print("TICKS,",lap,",",zone,",",",".join(samples))
			print("DRAIN,",lap,",",zone,",",city.horizon.pending.size(),",",peak_queue,",",released)
			assert(demo.world.save_world() and demo.world.events.size()<=demo.world.history_limit)
			Stats.sample("lap%d-zone%d"%[lap,zone])
			print("SOAK,",lap,",",zone,",",Engine.get_physics_frames()-begin,",",get_node_count(),",",
				Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),",",
				Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),",",OS.get_static_memory_usage(),",",
				FileAccess.get_file_as_bytes(demo.world._save_path()).size(),",",moved,",",changes)
		if lap==2:
			assert(Engine.get_physics_frames()-begin>=36000 and moved>1000. and changes>=200)
			print("AT_1200S ",moved," ",changes," ",released)
	assert(Engine.get_physics_frames()-begin>=48000 and changes>=300 and released==5*changes)
	var failed_holds := await links(demo)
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
	assert(get_node_count()==1 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
	if failed_holds:
		print("FAIL district holds ",failed_holds)
		quit(1)
		return
	print("PASS 1200s plus 400s repeat, distance ",moved," transitions ",changes," released ",released)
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

# Position 3 m to one side of each common boundary, then use normal walking physics.
# Noctis uses courts on two real bridges, not the expedition tile streamer.
func links(demo) -> int:
	var failed := 0
	var city = demo.districts
	assert(city.travel(0))
	var pad = demo.get_node("TouchControls")
	var screen := root.get_visible_rect().size
	finger(pad,1,pad.stick_center(screen)+Vector2.UP*pad.stick_radius(screen),true)
	finger(pad,2,pad.ACTIONS.RUN*screen,true)
	assert(demo.player.touch_sprint and demo.player.touch_move.y<-.95)
	assert(city.travel(1))
	assert(pad.touches.is_empty() and not demo.player.touch_sprint and demo.player.touch_move==Vector2.ZERO)
	print("TRANSFER dropped both pre-warp holds")
	for z in [0,4000]:
		for x in [-1000,1000,3000]:
			failed += await cross_edge(demo,Vector3(x,1,z),Vector3.RIGHT,false)
	for x in [-2000,0,2000,4000]:
		failed += await cross_edge(demo,Vector3(x,1,2000),Vector3.BACK,false)
	assert(city.travel(10))
	for x in [16050,16150]:
		failed += await cross_edge(demo,Vector3(x,1,70),Vector3.RIGHT,true)
	print("EDGES 10 district and 2 bridge boundaries in both directions, failures=",failed)
	return failed

func finger(pad,id: int,pos: Vector2,down: bool):
	var event := InputEventScreenTouch.new()
	event.index = id
	event.pressed = down
	event.position = pos
	assert(pad.handle_touch(event))

func cross_edge(demo, midpoint: Vector3, axis: Vector3, bridge: bool) -> int:
	var pad = demo.get_node("TouchControls")
	var screen := root.get_visible_rect().size
	assert(screen.is_equal_approx(Vector2(1559,720)))
	var failed := 0
	var city = demo.districts
	var p = demo.player
	p.position = midpoint-axis*3.
	p.rotation = Vector3.ZERO
	p.velocity = Vector3.ZERO
	if not bridge: city.stream(p.position)
	for i in (32 if Engine.physics_ticks_per_second==60 else 16): await physics_frame
	pad.overlay.sync()
	var start: int = city.night_city.court if bridge else city.district
	for signum in [1,-1]:
		var stick: Vector2 = pad.stick_center(screen)+Vector2(axis.x,axis.z)*pad.stick_radius(screen)*signum
		finger(pad,1,stick,true)
		finger(pad,2,pad.ACTIONS.RUN*screen,true)
		assert(p.touch_move.length()>.98 and p.touch_sprint)
		var worst := 0
		for frame in (50 if Engine.physics_ticks_per_second==60 else 25):
			var t := Time.get_ticks_usec()
			await physics_frame
			worst = maxi(worst,Time.get_ticks_usec()-t)
			assert(p.position.y>0.)
		var held: bool = p.touch_move.length()>.98 and p.touch_sprint and pad.stick_index==1
		finger(pad,2,pad.ACTIONS.RUN*screen,false)
		finger(pad,1,stick,false)
		assert(p.touch_move==Vector2.ZERO and not p.touch_sprint and pad.touches.is_empty())
		var finish: int = city.night_city.court if bridge else city.district
		print("EDGE,",midpoint.x,",",midpoint.z,",",signum,",",start,",",finish,",",worst,",",held,",",p.position)
		if not held or (p.position-midpoint).dot(axis)*signum<=2. or not p.is_on_floor() or (finish!=start)!=(signum>0):
			failed += 1
	return failed
