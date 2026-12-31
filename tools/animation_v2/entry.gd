extends SceneTree
## Run only with fresh XDG_DATA_HOME. --baseline exercises the same path without the patch.
var hz:=60
var baseline:=false
var args:=OS.get_cmdline_user_args()
func _initialize():
	for arg in args:
		if arg.begins_with("--rate="): hz=int(arg.get_slice("=",1))
	baseline=args.has("--baseline")
	Engine.physics_ticks_per_second=hz
	call_deferred("run")

func ticks(n:int):
	for j in n: await physics_frame

func run():
	assert(args.has("--disposable") and args.has("--touch") and not FileAccess.file_exists("user://tide.cfg"))
	print("ENTRY ",Engine.get_version_info().string," display=",DisplayServer.get_name()," hz=",hz," baseline=",baseline)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(7)
	var game=current_scene
	assert(game.ready_to_play)
	game.ui.toggle("")
	print("PACIFIC ",game.hero.position," hero=",game.hero.name)
	await ticks(hz)
	game.ui.touch.press(KEY_M)
	assert(game.ui.menu=="map")
	game.ui.touch.press(KEY_8)
	await ticks(10)
	game=current_scene
	assert(game.has_node("Mission"))
	var p=game.player
	print("NORTH ",p.position," ",game.get_node("TouchControls").enabled)
	await ticks(hz)
	var samples:=[]
	var timing:=[]
	var v2=game.get_node_or_null("MotionV2")
	assert((v2!=null)!=baseline)
	for i in hz*2:
		var begin:=Time.get_ticks_usec()
		await physics_frame
		samples.append(Time.get_ticks_usec()-begin)
		if v2: timing.append(v2.usec)
	samples.sort()
	timing.sort()
	print("IDLE nodes=",get_node_count()," resources=",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)," step_us=",samples[hz],"/",samples[int(hz*1.9)]," motion_us=",[] if baseline else [timing[hz],timing[int(hz*1.9)]])
	game.queue_free()
	await ticks(10)
	print("EXIT nodes=",get_node_count()," resources=",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	print("ENTRY_PASS")
	quit()
