extends "res://tools/interface/journey.gd"
## Run twice in *the same disposable directory*, in separate engine processes.
const C=preload("res://native/core/causal_v4/contract.gd")
const Disk=preload("res://native/core/save_v4/codec.gd")
var delivered:=0

func run():
	var args:=OS.get_cmdline_user_args()
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or "--disposable" not in args or "--interactive" not in args:
		quit(2)
		return
	var resume:bool="--resume" in args
	var boot_path:String=ProjectSettings.get_setting("application/run/main_scene")
	assert(boot_path=="res://native/core/boot/BootShell.tscn")
	assert(change_scene_to_file(boot_path)==OK)
	await scene_changed
	var until:=Time.get_ticks_msec()+25000
	while Time.get_ticks_msec()<until:
		if current_scene and current_scene.scene_file_path=="res://native/main.tscn" and paused: break
		if current_scene and current_scene.has_node("Message/Retry") and current_scene.retry.visible:
			push_error(current_scene.status.text)
			quit(1)
			return
		OS.delay_msec(1)
		await process_frame
	await frames(6)
	game=current_scene
	hub=game.ui.hub
	assert(game.ready_to_play and hub.page=="title" and paused)
	var before:=S.inspect(0)
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert(S.inspect(0)==before)
	if resume:
		assert(before.state=="ok" and not before.world)
		await press("continue")
	else:
		assert(before.state=="empty")
		await press("new")
		await press("confirm")
	await frames(12)
	game=current_scene
	assert(not paused and game.ui.menu=="" and game.causal.region=="ATLAS")
	var service=game.causal
	var db=service.db
	var world=service.world
	assert(service.abi()=="nw.causal/4.1" and service.network.landmarks.size()>=game.city.gates.size())
	var pay:=C.command("balance","account","ATLAS","turnstile",70)
	var grant:=C.command("item","ticket.1","ATLAS","admit")
	if not resume:
		assert(service.submit_command(pay).ok)
		service.checkpoint()
		assert(service.submit_command(grant).ok and db.pin("ticket.1"))
		var receipt:=C.command("report","notice","ATLAS","news")
		receipt.visibility="public"
		assert(service.submit_command(receipt).ok)
		assert(service.submit_command(C.command("balance","account","ATLAS","fare",-40)).ok)
		assert(service.get_projection("balance","account").value==30)
		world.restore_checkpoint()
		assert(db.generation==2 and db.archive.size()==1)
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		assert(paused and S.inspect(0).state=="ok" and not S.inspect(0).world)
	else:
		assert(db.generation==2 and db.seq==4 and db.archive.size()==1)
		assert(db.anchors=={"ticket.1":"t1.e2"} and db.archive[0].event_id=="t1.e3")
		assert(service.submit_command(pay).duplicate and not service.submit_command(grant).ok)
		assert(service.get_projection("item","ticket.1").value==1)
		assert(service.get_projection("balance","account").value==70)
		# Inject a future writer between launch and commit. No player files.
		var old:=Disk.encode(db)
		var file:String=world._save_path()
		var hash_before:=FileAccess.get_sha256(file)
		service.committed.connect(func(_event): delivered+=1)
		assert(S.World.Atomic.stage(file+".tmp",'{"version":1,"save_version":44}')==OK)
		var attempt:Dictionary=service.submit_command(C.command("balance","account","ATLAS","overlap",500))
		assert(not attempt.ok and attempt.error=="save" and delivered==0 and Disk.encode(service.db)==old)
		assert(service.db==world.causal and service.time_director.source==service.db)
		game.ui.touch.press(KEY_M)
		game.ui.touch.press(KEY_8)
		await frames(8)
		assert(game==current_scene and not game.entering_morozov and game.ui.hub.page=="slots")
		assert(FileAccess.get_sha256(file)==hash_before and S.inspect(0).state=="incompatible")
	paused=false
	unload_current_scene()
	await frames(10)
	assert(get_node_count()==1)
	print("W5_RESTART_PASS ", "resume" if resume else "autosave")
	quit()
