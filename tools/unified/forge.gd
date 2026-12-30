extends SceneTree
## Enter via the title scene and the same fast-travel button as a phone.
## No manual stage changes. Inject one corrupt transform only after the flight.
func _initialize(): call_deferred("run")
func run():
	root.disable_3d=true
	var rate:=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=rate
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 4: await process_frame
	var game=current_scene
	game.music.stop()
	OS.delay_msec(90) # Let the dummy audio thread drain the queued voice.
	var pad=game.ui.touch
	pad.press(KEY_M)
	pad.press(KEY_3)
	assert(game.ui.menu=="" and game.hero.position.is_equal_approx(game.points[2]))
	var ground=game.city.rim
	assert(ground.placements>120 and game.city.has_node("SkylineApron"))
	var sample_count:=0
	for section in game.city.solids:
		if not section[1].has_meta("relief"): continue
		var b:AABB=section[0]
		var node:MeshInstance3D=section[1]
		assert(b.is_equal_approx(node.transform*node.get_aabb()))
		var y:float=ground.ground(b.get_center())
		if y>.5: sample_count+=1
	assert(sample_count>100)
	var origin:Vector3=game.hero.position
	for i in 5: await physics_frame
	pad.press(KEY_V)
	pad.pad=Vector2(0,-1)
	for tick in 4*rate:
		await physics_frame
		assert(game.hero.position.y>=ground.ground(game.hero.position)-.001)
		assert(game.cam.position.y>=.1)
	assert(game.hero.position.distance_to(origin)>8. and ground.recoveries==0)
	pad.pad=Vector2.ZERO
	pad.press(KEY_V)
	for i in 4*rate: await physics_frame
	assert(game.grounded)
	var safe:Vector3=ground.last_safe
	game.hero.position.y=-6.
	for i in 3: await physics_frame
	assert(ground.recoveries==1 and game.hero.position.distance_to(safe)<.12)
	assert(not game.flying and game.cam.position.y>.25)
	print("FORGE_PASS ",rate,"Hz scans=",ground.placements," solid centres=",sample_count," return=",safe)
	game.queue_free()
	for i in 5: await process_frame
	quit()
