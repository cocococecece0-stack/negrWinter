extends SceneTree
const Screens=preload("res://native/cinematics_v2/screen.gd")
const Memory=preload("res://native/cinematics_v2/memory.gd")
var film
var game
class MotionProbe extends Node:
	signal footstep(surface,foot,point,level,id)
	signal action_impact(kind,point,level,id)
	signal wing_motion(phase,level,id)
	var poses:=[]
	func pose_cue(version,action,socket,level,id): poses.append([version,action,socket,level,id])
var count:=0

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--cine-test") or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func frames(n:int):
	for i in n: await process_frame

func finger(id:int,down:bool,cancel:=false):
	var ev:=InputEventScreenTouch.new()
	ev.index=id
	ev.pressed=down
	ev.canceled=cancel
	ev.position=Vector2(55,100)
	root.push_input(ev,true)

func verify(stop:String, id:String, location:Vector3, n:int):
	var prev=root.get_camera_3d()
	var mode=Input.mouse_mode
	var before:int=film.releases
	var token:int=film.generation
	var tag:=id+"/"+stop+"/"+str(n)
	var old=game.get_node("TouchControls") if film.story else game.ui
	var vis:bool=old.visible
	var scale:=Engine.time_scale
	var rewind=film.memory.played.duplicate()
	film.reduced=n%2==0
	film.bars=n%2==1
	assert(film.start(id,tag,location,token,"",null,"chorus"))
	assert(not film.start(id,tag,location,token) and not old.visible)
	assert(root.get_camera_3d()==film.lens.camera)
	film.seek(5.1)
	var c:int=film.fired.size()
	film.seek(.1)
	film.seek(5.1)
	assert(film.fired.size()==c)
	match stop:
		"focus": film.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		"rollback":
			if film.story: film._history(&"restore",{})
			else: film.stop("rollback")
		"pause":
			paused=true
			await frames(2)
			paused=false
		"abort": film.stop()
		"unload": film.stop("unload")
		"skip":
			finger(0,true)
			finger(2,true)
			finger(2,false)
			finger(0,false,true)
			assert(film.hold==0 and film.hand==-1)
			finger(0,true)
			await frames(36)
			finger(0,false)
		"full":
			film.seek(0.)
			await frames(60*23)
	film.stop()
	assert(film.releases==before+1 and film.mode=="" and old.visible==vis)
	assert(root.get_camera_3d()==prev and Input.mouse_mode==mode and Engine.time_scale==scale)
	assert(not film.start(id,tag,location,token))
	if stop not in ["skip","full"]: assert(film.memory.played==rewind)
	else: assert(film.memory.played.size()==rewind.size()+1)
	count+=1
	print("RESTORED ",id," ",stop," ",film.releases)

func run():
	seed(223707)
	root.disable_3d=true
	Engine.physics_ticks_per_second=60
	var proxy:=Memory.new()
	var before={"played_cutscenes":["old"]}
	proxy.read(before)
	assert(proxy.played.has("old") and before.played_cutscenes is Array)
	proxy.read({"played_cutscenes":{"version":9,"ids":{}}})
	proxy.finish("bad",null)
	assert(not proxy.writable and proxy.played.is_empty())
	assert(Screens.bounds(Vector2(1559,720),Vector2(2436,1125),Rect2(132,0,2172,1080)).position.x>83.)
	assert(Screens.bounds(Vector2(720,1559),Vector2(1125,2436),Rect2(0,132,1125,2172)).position.y>83.)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(4)
	game=current_scene
	film=game.get_node("CutsceneDirector")
	assert(film.mode=="intro")
	finger(0,true)
	finger(0,false)
	await frames(2)
	assert(film.mode=="menu" and film.t<.2)
	film._button("licenses")
	assert(film.screen.pages.size()>45 and "MIT" in film.screen.pages[0][0])
	var all:=JSON.stringify(film.screen.pages)
	assert("Quaternius" in all and "Cesium" in all and "Ryding" in all and "Permission is hereby granted" in all)
	film._button("back")
	var token:int=film.generation
	film.world_ready("bad",Vector3.ZERO,token)
	assert(film.mode=="" and game.ui.visible)
	film.world_ready("slot_01",Vector3.ZERO,token)
	assert(film.ready_slot.is_empty())
	token=film.generation
	film.first_frame_ready(token)
	film.play_requested("slot_01",token)
	assert(film.waiting)
	await frames(8)
	film.world_ready("slot_01",game.hero.position,token)
	assert(film.mode=="descent")
	await frames(103)
	assert(film.mode=="" and game.ui.visible and game.ui.touch.hands.is_empty())
	print("PASS intro, immediate skip, wait, stale, invalid, licenses, margins")
	var pad=game.ui.touch
	pad.simulate(1,pad.center,true)
	pad.stick(pad.center+Vector2.UP*68.)
	var low:=1e3
	var high:=-1e3
	var start:Vector3=game.hero.position
	for tick in 138:
		await physics_frame
		var h:float=game.hero.legs[0][2].global_position.y-game.hero.global_position.y
		low=minf(low,h)
		high=maxf(high,h)
	pad.simulate(1,Vector2.ZERO,false)
	print("CONTACT ankle ",low," ",high," metres=",start.distance_to(game.hero.position)," events=",film.audio.variations)
	assert(film.audio.variations.has("asphalt") and start.distance_to(game.hero.position)>1.)
	var mock:=MotionProbe.new()
	root.add_child(mock)
	film.ports.connect_live(film,mock,mock)
	mock.footstep.emit("metal","L",Vector3.ZERO,.8,"id1")
	mock.footstep.emit("metal","L",Vector3.ZERO,.8,"id1")
	mock.action_impact.emit("switch",Vector3.ZERO,.7,"id2")
	mock.wing_motion.emit("open",.7,"id3")
	assert(film.audio.variations.metal==1 and film.audio.seen.has("motion/id2") and film.audio.seen.has("motion/id3"))
	assert(film.start("signal","rig",game.hero.position+Vector3.UP,film.generation))
	await frames(446)
	film.stop()
	assert(mock.poses[-1][1]=="cancel")
	assert(mock.poses.any(func(row):return row[2]=="jaw"))
	film.ports.detach()
	mock.queue_free()
	print("PASS contacts, dedup, gesture, jaw and cancel")
	var old_hp:int=game.boss_hp
	var initial_shots:int=game.shots.size()
	for id in ["guardian","gate"]:
		var point:Vector3=game.boss.position if id=="guardian" else game.city.gates[0]
		for reason in ["abort","focus","pause","unload","rollback","skip","full"]:
			film.memory.played.clear()
			await verify(reason,id,point,count)
	assert(game.boss_hp==old_hp and game.shots.size()==initial_shots)
	film.memory.played.clear()
	game.hero.position=game.city.gates[0]+Vector3.UP*2.
	await frames(4)
	assert(film.key=="gate" and film.anchor==game.city.gates[0]+Vector3.UP*2.5)
	film.stop("skip")
	game.stage=3
	game.travel(2)
	game.hero.position=game.boss.position+Vector3.BACK*20.
	await frames(4)
	assert(film.key=="guardian" and game.boss_hp==old_hp)
	film.stop("skip")
	print("PASS positioned Tide seal and forge, no auto-fire")
	assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
	await frames(8)
	game=current_scene
	film=game.get_node("CutsceneDirector")
	film.stop()
	var cam:=Camera3D.new()
	game.add_child(cam)
	cam.global_position=Vector3(3,1,2)
	assert(film.credit_view("m1",cam,film.generation))
	assert(film.borrow("credits"))
	film.origin=film.lens.previous.global_transform
	film.t=8.1
	await frames(2)
	assert(film.lens.camera.global_position==cam.global_position)
	film._button("pause")
	var stamp:float=film.t
	await frames(3)
	assert(stamp==film.t)
	cam.queue_free()
	film._button("pause")
	film._button("fast")
	await frames(3)
	assert(film.lens.camera.global_position.is_equal_approx(film.origin.origin))
	film.stop()
	print("PASS credits marker, pause, local cut after unload")
	var old:=JSON.stringify(film.story.memory.data)
	var at:=Vector3(-3.8,1.59,1.1)
	for id in ["arrival","breach","signal","answer"]:
		for reason in ["abort","focus","pause","unload","rollback","skip","full"]:
			film.memory.played.clear()
			await verify(reason,id,at,count)
	assert(JSON.stringify(film.story.memory.data)==old)
	var terrain:=Node3D.new()
	game.add_child(terrain)
	assert(film.start("signal","terrain",at,film.generation,"",null,"",0,terrain))
	terrain.queue_free()
	await frames(4)
	assert(film.mode=="" and game.get_node("TouchControls").visible)
	assert(not film.start("unknown","absent",at,film.generation))
	assert(not film.start("arrival","invalid",Vector3.INF,film.generation))
	assert(film.start("breach","echo",at,film.generation,"echo"))
	assert(film.track.duration<6.)
	film.stop("skip")
	assert(film.start("breach","macro",at,film.generation,"macro"))
	film.stop("skip")
	assert(game.world.save_world())
	var played:Dictionary=film.memory.played.duplicate()
	assert(film.start("signal","exit",at,film.generation))
	assert(reload_current_scene()==OK)
	await frames(10)
	film=current_scene.get_node("CutsceneDirector")
	assert(film.memory.played==played and film.story.memory.id()=="spool")
	print("PASS reload, played=",played," unchanged ticket")
	film.stop("abort")
	current_scene.queue_free()
	await frames(10)
	assert(get_node_count()==1 and AudioServer.bus_count==1)
	print("PASS contracts ",count)
	quit()
