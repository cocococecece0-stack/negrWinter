extends "res://tools/characters_v6/boot.gd"
## Two processes using one explicitly disposable save directory. Continue may
## open the expedition directly. Never wait on the Atlas-only ready_to_play
## flag of a world which is already running the district controller.
func verify():
	var args=OS.get_cmdline_user_args()
	if not "--disposable" in args or not "--interactive" in args or not "cast-restart-" in OS.get_environment("XDG_DATA_HOME"):
		quit(2)
		return
	root.disable_3d=true
	var returning:=args.has("--continue")
	assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
	var limit=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<limit:
		await process_frame
		if current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU:break
	var front=current_scene.front
	check(front.active_record.state==("ok" if returning else "empty"),"disposable header")
	if errors:
		quit(1)
		return
	if returning:
		front.choose("continue")
	else:
		front.choose("new")
		front.choose("confirm")
	var atlas:=false
	while Time.get_ticks_msec()<limit:
		OS.delay_msec(4)
		await process_frame
		if not current_scene: continue
		if current_scene.has_node("Mission") and current_scene.get("player")!=null:break
		if current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.ERROR:break
		if not atlas and current_scene.get("ready_to_play")==true:
			atlas=true
			print("ATLAS ",current_scene.scene_file_path)
			check(current_scene.ui.menu=="","atlas ready")
			check(current_scene.save_game(),"slot save")
			current_scene.ui.touch.press(KEY_M)
			current_scene.ui.touch.press(KEY_8)
	var scene=current_scene
	if not scene or not scene.has_node("Mission"):
		print("FAILED boot ",scene," phase ",scene.get("phase") if scene else -1)
		quit(1)
		return
	for i in 40:await physics_frame
	var host=scene.get_node("MotionV2")
	var actor=host.body.actor
	var layer=actor.rig.get_node_or_null("FollowThrough")
	check(layer and layer.samples>0,"live skeleton modifier")
	check(scene.player.is_on_floor() and scene.get_node("TouchControls").enabled,"controlled")
	for cut in host.body.Looks.Catalog.outfits:
		check(host.wardrobe(cut),"outfit "+cut)
		for i in 5: await physics_frame
		check(host.body.actor==actor and host.body.outfit==cut,"stable body "+cut)
		check(actor.rig.get_node("FollowThrough")==layer,"one visual layer")
		check(scene.player.viewmodel.arms[1].get_node_or_null("GripRight")!=null,"glove")
	check(host.wardrobe(""),"automatic outfit")
	scene.player.toggle_view()
	for i in 12:await physics_frame
	check(host.body.last_mode==0 and scene.player.shoulder.enabled,"third person")
	scene.player.toggle_view()
	for i in 8:await physics_frame
	check(host.body.last_mode==1 and not scene.player.shoulder.enabled,"first person")
	check(scene.world.save_world(),"save expedition")
	print("CAST7_BOOT continue=",returning," atlas=",atlas," live=",scene.scene_file_path," sample=",layer.samples," errors=",errors)
	scene.queue_free()
	for i in 10:await process_frame
	quit(int(not errors.is_empty()))
