extends "res://tools/perf/wave9_slot6_route.gd"
## Two processes sharing a disposable slot previously written by the game.
## Stop in LINK_FIELD without altering the marker or touching the save.
func exercise()->bool:
	if change_scene_to_file(SHELL)!=OK:return false
	if not await wait_for(func():return settled(SHELL) and is_instance_valid(current_scene.front)):return false
	var boot=current_scene
	var stamp:Dictionary=boot.Entry.active_header()
	check(stamp.world,"real continue")
	await press("continue")
	if not await wait_for(func():return boot.phase==boot.Phase.LINK_FIELD):return false
	var tracker=load("res://native/core/boot/startup.gd")
	if "--cut" in args:
		check(tracker.report().pending and tracker.report().last=="field_link","pending trace")
		return true
	check(tracker.report().previous_unfinished.get("last","")=="field_link","recovered last stage")
	boot.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	for i in 5:await process_frame
	check(boot.linker.pins.is_empty() and boot.suspended and not boot.world,"cancelled link pins")
	boot.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if not await wait_for(func():return boot.phase==boot.Phase.LINK_FIELD):return false
	boot.back.pressed.emit()
	if not await wait_for(func():return is_instance_valid(boot.front)):return false
	check(boot.Entry.active_header()==stamp and not boot.field_scene,"unchanged header")
	await press("continue")
	if not await wait_for(func():return settled(FIELD) and current_scene.has_node("Mission")):return false
	for i in 45:await physics_frame
	check(current_scene.player.is_on_floor() and current_scene.districts.tiles.size()==25,"playable")
	var report:Dictionary=tracker.report()
	check(not report.pending and report.last=="field_stream_ready","settled marker")
	check(report.events.size()<=32 and not JSON.stringify(report).contains("slot_"),"bounded report")
	print("LOCAL ",tracker.summary())
	return true

func run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	check(await exercise(),"interrupted Continue")
	print("W9_INTERRUPT ",errors)
	quit(int(not errors.is_empty()))
