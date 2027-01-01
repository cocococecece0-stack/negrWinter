extends "res://tools/wave7/connected/closet.gd"
## Same public BootShell / Atlas / Field path on both comparison checkouts.
var last:=0
var worst:=0
var ticks:=0
func frame():
	var now:=Time.get_ticks_usec()
	if last:worst=maxi(worst,now-last)
	last=now
	ticks+=1

func point(label:String):
	print("ENTRY ",label," at_ms=",Time.get_ticks_msec()," max_gap_us=",worst," frames=",ticks,
		" static_peak=",OS.get_static_memory_peak_usage()," nodes=",get_node_count(),
		" resources=",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		" scale=",root.scaling_3d_scale," msaa=",root.msaa_3d," cap=",Engine.max_fps)
	worst=0

const FIELD:="res://native/morozov_destructible_demo.tscn"

func title_tap(front,key:String):
	await frames(2)
	var b:Button=front.buttons[key]
	assert(not b.disabled and b.is_visible_in_tree(),key)
	var pos:=b.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=9
		e.pressed=down
		e.position=pos
		root.push_input(e,true)

func settings(front):
	await title_tap(front,"settings")
	await title_tap(front,"general")
	await title_tap(front,"diagnostics")
	await frames(3)
	var desk=front.surface
	assert(desk.reporting and desk.report_text.contains("мс от запуска"))
	if "--expect-gap" in flags:
		assert(desk.report_text.contains("нет отметки выхода") and desk.report_text.contains("field_request"))
	if "--resume" in flags:
		assert(desk.report_text.contains("Предыдущий запуск"))
	await title_tap(front,"refresh_report")
	await title_tap(front,"report_close")
	await title_tap(front,"picture")
	await title_tap(front,"quality2")
	await title_tap(front,"apply")
	assert(Engine.max_fps==30 and desk.saved.quality==2)
	await title_tap(front,"quality1")
	await title_tap(front,"fps2")
	await title_tap(front,"apply")
	assert(Engine.max_fps==60 and desk.saved.quality==1)
	await title_tap(front,"quality0")
	await title_tap(front,"apply")
	assert(Engine.max_fps==30 and is_equal_approx(root.scaling_3d_scale,.85))
	await title_tap(front,"resume")
	print("W9S7_SETTINGS_PASS")

func start_game(resume:bool):
	root.disable_3d=not ("--draw" in flags)
	root.size=Vector2i(2436,1125) if resume or "--large" in flags else Vector2i(960,444)
	assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
	await scene_changed
	var shell=current_scene
	await wait_for(func():return shell.front and shell.phase==shell.Phase.MENU)
	var front=shell.front
	print("BOOT record=",front.active_record.state," root=",root.size," canvas=",root.get_visible_rect().size)
	if "--settings-check" in flags: await settings(front)
	if resume:
		assert(front.active_record.state=="ok")
		await title_tap(front,"continue")
		# A kill before Session saves can leave the last committed Atlas scene.
		# Only the explicit interrupted run may have that earlier checkpoint.
		await wait_for(func():return current_scene and (current_scene.scene_file_path==FIELD or (
			"--expect-gap" in flags and current_scene.scene_file_path=="res://native/main.tscn"
			and current_scene.ready_to_play and current_scene.ui.menu=="")))
		if current_scene.scene_file_path!=FIELD:
			print("RECOVERY original Atlas checkpoint")
			await frames(9)
	else:
		assert(front.active_record.state=="empty")
		await title_tap(front,"new")
		await title_tap(front,"confirm")
		await wait_for(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu=="")
		await frames(9)
	scene=current_scene

func check_balance():
	if "--balance" not in flags: return
	assert(is_equal_approx(root.scaling_3d_scale,.85) and Engine.max_fps==30)
	assert(root.msaa_3d==Viewport.MSAA_DISABLED)

func run():
	seed(9107)
	process_frame.connect(frame)
	point("init")
	var resume:bool="--resume" in flags
	await start_game(resume)
	if scene.scene_file_path!="res://native/morozov_destructible_demo.tscn":
		point("atlas")
		check_balance()
		var pad=scene.ui.touch
		assert(pad and not paused)
		pad.press(KEY_M)
		assert(scene.ui.menu=="map")
		point("request")
		pad.press(KEY_8)
		assert(scene.entering_morozov and not pad.hands)
		await scene_changed
		scene=current_scene
	assert(scene.scene_file_path==FIELD)
	check_balance()
	point("field_ready")
	await frames(30)
	assert(scene.player and scene.get_node("TouchControls").overlay.hub)
	check_balance()
	if "--balance" in flags:
		var diag=load("res://native/interface/acceptance.gd")
		var info:String=diag.report()
		assert(info.contains("field_apply") and info.contains("Лимит 30"))
		assert(not diag.writes_failed and diag.errors.snapshot()[2]==0)
		if not resume: assert(info.contains("field_request"))
		if "--draw" in flags: assert(info.contains("field_frame"))
		print("ACCEPTANCE ",info.get_slice("Предыдущий запуск",0).replace("\n"," | "))
	point("field_live")
	assert(not scene.world.save_failed)
	unload_current_scene()
	await frames(12)
	point("exit")
	print("W9S7_ENTRY_PASS resume=",resume)
	quit()
