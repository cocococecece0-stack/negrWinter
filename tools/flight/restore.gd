extends "res://tools/flight/pilot.gd"
const Slot=preload("res://native/flight/continuation.gd")

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	if scene_id>=0:
		# Simulate an unlocked existing slot only. No quest completion is tested.
		game.mission.completed=true
		game.mission.stage=3
		game.world.progress.merge({"completed":true,"stage":3},true)
		S.remember(game,scene_id)
	launch()
	key(KEY_SPACE,true)
	await hold(3.)
	key(KEY_SPACE,false)
	await hold(1.)
	var start:=at()
	var cruise:Vector3=f.measured
	var old_yaw:float=f.heading
	if scene_id<0:game.save_game()
	else:check(game.world.save_world(),"save")
	var rec:=S.inspect(S.active)
	check(rec.state=="ok" and rec.world==(scene_id>=0),"slot")
	print("SAVED ",rec.city," region=",rec.region," ",start," ",cruise)
	# The normal slot handler decides the scene and calls reach.resume.
	hub.load_slot(S.active)
	await scene_changed
	game=current_scene
	await frames(7)
	f=game.player.flight if scene_id>=0 else game.flight
	print("RETURN ",at()," ",f.phase," v=",f.measured)
	check(air() and absf(angle_difference(f.heading,old_yaw))<.03 and at().distance_to(start)<14.,"air restore")
	check(f.measured.distance_to(cruise)<9.,"inertia")
	var bad:={}
	Slot.write(bad,start,cruise,old_yaw,0)
	check(not Slot.valid(bad,2),"frame guard")
	bad.y=NAN
	check(not Slot.valid(bad,0),"invalid save")
	before=at()
	motion=game.get_node("MotionV2")
	await land()
	if scene_id<0:
		game.save_game()
		check(not game.profile.has_section_key("run",Slot.KEY),"atlas cleared")
	else:
		check(not game.world.progress.has(Slot.KEY),"field cleared")
		check(game.world.save_world(),"save touchdown")
	await finish()
