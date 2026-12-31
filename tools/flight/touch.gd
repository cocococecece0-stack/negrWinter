extends "res://tools/flight/pilot.gd"

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	assert(scene_id>=0)
	var screen:=root.get_visible_rect().size
	for mirror in [false,true]:
		O.values.left=mirror
		O.values.layout=1 if mirror else 0
		pad.overlay.mirror=mirror
		pad.overlay.layout()
		if not air(): launch()
		await frames(6)
		var stick:Vector2=pad.stick_center(screen)+Vector2.UP*pad.stick_radius(screen)*.9
		touch(1,stick,true)
		touch(2,point("RUN"),true)
		touch(3,screen*.5,true)
		touch(4,point("JUMP"),true)
		drag(3,screen*.5+Vector2(32,18),Vector2(32,18))
		check(f.look.length()>.01,"drag")
		check(pad.touches.size()==4 and pad.look_index==3 and pad.stick_index==1,"4 roles")
		var h:float=at().y
		var course:float=f.heading
		await frames(hz*2)
		check(at().y>h+12. and absf(angle_difference(course,f.heading))<.01,"free look climb")
		touch(3,screen*.5,false)
		touch(4,point("JUMP"),false)
		await frames(5)
		check(pad.touches.size()==2 and f.phase=="boost","stick + power")
		touch(4,point("BREAK"),true)
		check(f.boost_left>0.,"rush")
		touch(4,point("BREAK"),false)
		touch(2,point("RUN"),false)
		check(pad.touches.size()==1 and game.player.touch_move.y<-.5,"stick")
		pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		check(pad.touches.is_empty() and game.player.touch_move==Vector2.ZERO,"focus")
		print("TOUCH left=",mirror," altitude=",f.agl," phase=",f.phase)
	for i in 10:
		var command:String=["ATLAS","PREFS","PAUSE"][i%3]
		await tap(point(command))
		check(paused,"open "+command)
		var position:=at()
		await frames(4)
		check(position.is_equal_approx(at()),"no drift")
		if hub.visible:hub.close()
		else:pad.overlay.close()
		await frames(4)
		check(not paused and air() and pad.touches.is_empty() and motion.last_capture.camera_owner=="flight","close "+command)
	print("MENUS 10")
	before=at()
	await land()
	await finish()
