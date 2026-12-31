extends SceneTree
## Two separate invocations, one empty XDG directory, no profile edits.
var errors:Array[String]=[]

func _initialize():call_deferred("verify")

func check(ok:bool,what:String):
	if not ok:
		errors.append(what)
		print("FAIL ",what)

func verify():
	var args=OS.get_cmdline_user_args()
	if not "--disposable" in args or not "--interactive" in args or not "cast-restart-" in OS.get_environment("XDG_DATA_HOME"):
		quit(2)
		return
	root.disable_3d=true
	var resume:bool="--continue" in args
	if change_scene_to_file("res://native/core/boot/BootShell.tscn")!=OK:
		quit(3)
		return
	for i in 400:
		await process_frame
		if current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU:break
	if not current_scene or not current_scene.get("front"):
		print("FAIL missing BootShell menu, pass --title-menu")
		quit(1)
		return
	var front=current_scene.front
	print("BOOT_MENU ",front.active_record.state," continue=",resume)
	check(front.active_record.state==("ok" if resume else "empty"),"profile")
	if errors:
		quit(1)
		return
	if resume:
		front.choose("continue")
	else:
		front.choose("new")
		front.choose("confirm")
	var limit=Time.get_ticks_msec()+95000
	while Time.get_ticks_msec()<limit:
		# The loader uses background workers, not simulation time.
		OS.delay_msec(5)
		await process_frame
		if current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.ERROR:break
		if current_scene and current_scene.name!="BootShell" and current_scene.get("ready_to_play")==true:break
	var game=current_scene
	if not game or game.name=="BootShell" or not game.has_node("MotionV2"):
		print("FAIL boot transfer ",game.name, " ",game.status.text if game.name=="BootShell" else game.get("ready_to_play"))
		quit(1)
		return
	for i in 10:await physics_frame
	var director=game.get_node("MotionV2")
	var first=director.body.actor
	check(game.ui.menu=="" and game.ready_to_play,"active game")
	check(first.rig.get_bone_count()==69,"real suit")
	check(game.save_game(),"disc save")
	print("BOOT_WORLD ",game.scene_file_path," costume=",director.body.outfit," slot=",game.profile.get_value("run","stage",-1))
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	for i in 40:await physics_frame
	game=current_scene
	var v=game.get_node("MotionV2")
	var p=game.player
	var pad=game.get_node("TouchControls")
	check(pad.enabled and p.is_on_floor(),"Morozov controller")
	var identity=v.body.actor.get_instance_id()
	var hand=p.viewmodel.arms[1]
	for outfit in v.body.Looks.Catalog.outfits:
		check(v.wardrobe(outfit),"change "+outfit)
		for i in 4:await physics_frame
		check(v.body.actor.get_instance_id()==identity and v.body.outfit==outfit,"stable "+outfit)
		check(hand.get_node_or_null("GripRight")!=null and not hand.visible,"wrist "+outfit)
		check(v.body.lower.visible and v.body.actor.rig.get_bone_count()==69,"body "+outfit)
	var size=root.get_visible_rect().size
	var e:=InputEventScreenTouch.new()
	e.index=7
	e.position=pad.stick_center(size)
	e.pressed=true
	pad.handle_touch(e)
	var drag:=InputEventScreenDrag.new()
	drag.index=7
	drag.relative=Vector2.UP*pad.stick_radius(size)*.55
	drag.position=e.position+drag.relative
	pad.handle_touch(drag)
	for i in 4:await physics_frame
	p.toggle_view()
	for i in 16:await physics_frame
	print("SHOULDER enabled=",p.shoulder.enabled," mode=",v.body.last_mode," lower=",v.body.lower.visible," touches=",pad.touches.keys())
	check(p.shoulder.enabled and v.body.last_mode==0 and v.body.lower.visible,"shoulder pose")
	check(pad.touches.has(7) and p.touch_move.length()>.2,"retain movement until lift")
	e.pressed=false
	e.canceled=true
	pad.handle_touch(e)
	p.toggle_view()
	p.camera.rotation.x=-1.38
	for i in 6:await physics_frame
	check(pad.touches.is_empty() and p.touch_move.is_zero_approx(),"release")
	check(v.body.last_mode==1 and v.body.lower.visible and not hand.visible,"return to feet")
	print("CAST_BOOT ",resume," errors=",errors)
	game.queue_free()
	for i in 8:await process_frame
	quit(int(not errors.is_empty()))
