extends SceneTree
## Run in three independent processes sharing one disposable directory.
## No progress flags, scene injection, asset substitutions or camera overrides.
const S=preload("res://native/interface/session.gd")
const Pose=preload("res://native/core/save_v4/footing.gd")
const BOOT="res://native/core/boot/BootShell.tscn"
const FIELD="res://native/morozov_destructible_demo.tscn"
const ARENA="res://native/main.tscn"
var hz:=60
var started:=0
var stops:=0

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or not "--disposable" in OS.get_cmdline_user_args() or not "--title-menu" in OS.get_cmdline_user_args():
		quit(2)
		return
	hz=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=hz
	call_deferred("run")

func ticks(n:int):
	for i in n: await physics_frame

func touch(at:Vector2,down:bool):
	var event:=InputEventScreenTouch.new()
	event.index=7
	event.position=at
	event.pressed=down
	root.push_input(event,true)

func screen(key:String):
	await process_frame
	var button:Button=current_scene.front.buttons[key]
	assert(button.is_visible_in_tree() and not button.disabled)
	var at:=button.get_global_rect().get_center()
	touch(at,true)
	touch(at,false)
	await process_frame

func wait_for(path:String):
	var until:=Time.get_ticks_msec()+85000
	while Time.get_ticks_msec()<until:
		if current_scene and current_scene.scene_file_path==path: break
		if current_scene and current_scene.scene_file_path==BOOT and current_scene.retry.visible:
			push_error(current_scene.status.text)
			quit(1)
			return
		await process_frame
	assert(current_scene and current_scene.scene_file_path==path)
	await ticks(hz)
	assert(not paused and root.get_camera_3d()!=null and get_nodes_in_group("causal_v4")==[current_scene.causal])
	print("ENTRY ",path," elapsed_ms=",Time.get_ticks_msec()-started," nodes=",get_node_count()," tick=",current_scene.causal.db.tick)

func tree_changed_guard(game):
	for i in 10:
		if not current_scene: break
		await process_frame
		if current_scene!=game: break
	if not current_scene:
		assert(S.expedition(self)==ERR_BUSY and not S.select(2))

func run():
	var args:=OS.get_cmdline_user_args()
	var step:=2 if "--field" in args else (1 if "--continue" in args else 0)
	started=Time.get_ticks_msec()
	assert(ProjectSettings.get_setting("application/run/main_scene")==BOOT)
	assert(change_scene_to_file(BOOT)==OK)
	await scene_changed
	var boot=current_scene
	while not is_instance_valid(boot.front): await process_frame
	boot.progress.connect(func(dto):
		if stops==0 and dto.get("state","")=="preparing" and dto.get("loaded",0)>0:
			stops+=1
			boot.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			boot.notification(Node.NOTIFICATION_APPLICATION_RESUMED))
	var before:=S.inspect(0)
	assert(before.state==("empty" if step==0 else "ok") and before.world==(step==2))
	var expected:=ConfigFile.new()
	if step>0: assert(expected.load("user://qa-position.cfg")==OK)
	if step==0:
		await screen("new")
		await screen("confirm")
	else:
		await screen("continue")
	await wait_for(FIELD if step==2 else ARENA)
	var game=current_scene
	var at:Vector3
	if step==0:
		assert(stops==1 and game.ready_to_play and game.ui.menu=="")
		var pad=game.ui.touch
		var stick:Vector2=pad.center+Vector2.UP*62.*pad.hud_unit()*pad.button_scale()
		var origin:Vector3=game.hero.position
		touch(stick,true)
		await ticks(hz)
		touch(stick,false)
		await ticks(8)
		at=game.hero.position
		assert(at.distance_to(origin)>1. and game.grounded and pad.hands.is_empty())
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		assert(paused and S.inspect(0).state=="ok" and game.profile.has_section_key("run",Pose.KEY))
	elif step==1:
		at=game.hero.position
		assert(stops==1 and at.distance_to(expected.get_value("qa","position"))<.15,str(at))
		assert(game.causal.db.tick>=expected.get_value("qa","tick"))
		game.ui.touch.press(KEY_M)
		game.ui.touch.press(KEY_8)
		await tree_changed_guard(game)
		await wait_for(FIELD)
		game=current_scene
		var p=game.player
		var ctl=game.get_node("TouchControls")
		var size:=root.get_visible_rect().size
		var stick:Vector2=ctl.stick_center(size)+Vector2.UP*ctl.stick_radius(size)*.69
		var origin:Vector3=p.position
		touch(stick,true)
		await ticks(hz)
		touch(stick,false)
		await ticks(8)
		at=p.position
		assert(at.distance_to(origin)>1. and p.is_on_floor() and p.touch_move==Vector2.ZERO,str([at,origin]))
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		assert(paused and not game.world.save_failed and S.inspect(0).world)
		assert(game.world.extra_fields.has(Pose.KEY))
	else:
		at=game.player.position
		assert(at.distance_to(expected.get_value("qa","position"))<.16,str([at,expected.get_value("qa","position"),game.world.extra_fields]))
		assert(game.causal.db.tick>=expected.get_value("qa","tick") and game.player.is_on_floor())
		assert(game.world.save_world() and S.inspect(0).world)
	if step!=2:
		var tick:int=game.causal.db.tick
		await ticks(10)
		assert(game.causal.db.tick==tick)
		expected.set_value("qa","position",at)
		expected.set_value("qa","tick",tick)
		assert(expected.save("user://qa-position.cfg")==OK)
		game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	paused=false
	unload_current_scene()
	for i in 10: await process_frame
	assert(get_node_count()==1 and not is_instance_valid(boot) and get_nodes_in_group("causal_v4").is_empty())
	print("JOURNEY_PASS hz=",hz," step=",step," pos=",at," suspend_during_load=",stops)
	quit()
