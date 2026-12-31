extends "res://tools/flight/pilot.gd"
## Two separate process launches in the same disposable profile. Flight starts
## at the default Atlas spawn. No actor position, slot or campaign edits.
var states:Array[String]=[]
var messages:=0
var last_telemetry:={}
var cloud_peak:=0.

func receive(data:Dictionary):
	messages+=1
	last_telemetry=data
	if states.is_empty() or states.back()!=data.state: states.append(data.state)
	cloud_peak=maxf(cloud_peak,data.above_clouds)
	check(absf(data.speed_kmh-f.measured.length()*3.6)<.001 and data.height_m==f.agl,"instruments")
	check(data.state==f.phase and is_finite(data.pitch_rad),"phase")

func run():
	var args:=OS.get_cmdline_user_args()
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") and "--disposable" in args and "--interactive" in args)
	hz=arg("hz",30)
	Engine.physics_ticks_per_second=hz
	root.disable_3d=not "--watch" in args
	var resume:bool="--resume" in args
	var boot_path:String=ProjectSettings.get_setting("application/run/main_scene")
	assert(boot_path=="res://native/core/boot/BootShell.tscn")
	assert(change_scene_to_file(boot_path)==OK)
	await scene_changed
	var until:=Time.get_ticks_msec()+45000
	while Time.get_ticks_msec()<until:
		if current_scene and current_scene.scene_file_path=="res://native/main.tscn" and paused:break
		OS.delay_msec(1)
		await process_frame
	await frames(6)
	game=current_scene
	hub=game.ui.hub
	assert(game.ready_to_play and hub.page=="title" and paused)
	if resume:
		assert(S.inspect(0).state=="ok")
		await press("continue")
	else:
		assert(S.inspect(0).state=="empty")
		await press("new")
		await press("confirm")
	await frames(12)
	game=current_scene
	assert(not paused and game.ui.menu=="")
	hub=game.ui.hub
	pad=game.ui.touch
	f=game.flight
	f.flight_changed.connect(receive)
	motion=game.get_node("MotionV2")
	origin=at()
	before=origin
	var render=game.get_node("RenderV4")
	render.cloud_layer_crossed.connect(func(up):crossings.append(up))
	if not resume:
		render.present(16.,"storm",true)
		await frames(8)
		launch()
		key(KEY_SPACE,true)
		await hold(6.)
		key(KEY_SPACE,false)
		key(KEY_D,true)
		await hold(.65)
		key(KEY_D,false)
		await hold(1.)
		check(air() and high>110. and "bank" in states and "glide" in states,"launch")
		check(render.last_weather=="storm" and true in crossings and cloud_peak>.8,"storm deck")
		check(game.save_game() and S.inspect(0).state=="ok","air save")
	else:
		check(air() and f.agl>80.,"restart above deck")
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await frames(4)
		game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		if hub.visible:hub.close()
		await frames(8)
		check(not paused and air(),"resume controls")
		before=at()
		key(KEY_CTRL,true)
		await hold(6.)
		key(KEY_CTRL,false)
		check(states.count("dive")==1 and states.has("recover") and air(),"held dive latch")
		await land()
		check(not last_telemetry.enabled and last_telemetry.land,"touchdown notification")
		var start:=at()
		key(KEY_W,true)
		await frames(hz/2)
		key(KEY_W,false)
		check(at().distance_to(start)>.2,"walking")
	check(messages>18,"signal stream")
	print("BOOT_MOBILITY resume=",resume," states=",states," messages=",messages," above=",cloud_peak," front=",render.last_weather)
	await finish()
