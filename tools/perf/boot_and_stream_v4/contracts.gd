extends SceneTree
const Shell = "res://native/core/boot/BootShell.tscn"
const Entry = preload("res://native/core/boot/entry.gd")
const Disk = Entry.Profile
const Old := "[run]\nstage=3\nxp=51\n[graphics]\nquality=2\n"
const Future := "; negrWinter profile v22\n[run]\nstage=5\n"
var arrivals := 0
var skipped := 0

func _initialize():
	if not OS.has_feature("editor") or OS.get_environment("BOOT_FIXTURE") != OS.get_environment("XDG_DATA_HOME") or not OS.get_user_data_dir().begins_with(OS.get_environment("BOOT_FIXTURE") + "/") or OS.get_environment("BOOT_FIXTURE").is_empty():
		quit(2)
		return
	run.call_deferred()

func test_launch():
	assert(change_scene_to_file(Shell) == OK)
	await scene_changed
	var shell = current_scene
	shell.interactive_ready.connect(func(_world): arrivals += 1)
	shell.skip_requested.connect(func(): skipped += 1)
	shell.intro_requested.connect(func(_world): assert(false,"Unexpected intro"))
	shell.request_intro()
	shell.request_skip()
	shell.request_skip()
	return shell

func run():
	root.disable_3d = true
	assert(not FileAccess.file_exists(Disk.RUN))
	assert(Entry.inspect().source == "new")
	assert(not ProjectSettings.has_setting("application/boot_splash/fullsize"))
	for setting in ["show_image","image","stretch_mode","use_filter","bg_color","minimum_display_time"]:
		var path: String = "application/boot_splash/"+setting
		assert(ProjectSettings.has_setting(path))
		print("SETTING ",path," ",ProjectSettings.get_setting(path))
	assert(ProjectSettings.get_setting("application/boot_splash/minimum_display_time")==0)
	for path in Entry.REQUIRED + [Entry.DISTRICTS]: assert(ResourceLoader.exists(path))
	assert(not ResourceLoader.has_cached(Entry.WORLD))
	for bad in ["[run]\nstage=-7\n",Future,Disk.HEAD+Old]:
		assert(Disk.Atomic.stage(Disk.RUN,bad)==OK)
		var saved := FileAccess.get_file_as_bytes(Disk.RUN)
		var error_ui = await test_launch()
		for i in 6: await process_frame
		assert(error_ui.retry.visible and not ResourceLoader.has_cached(Entry.WORLD))
		error_ui.retry.pressed.emit()
		await process_frame
		assert(FileAccess.get_file_as_bytes(Disk.RUN)==saved)
		print("BLOCK ",Entry.inspect().error," unchanged bytes=",saved.size())
		unload_current_scene()
		await process_frame
	assert(Disk.Atomic.stage(Disk.RUN+".bak",Old)==OK)
	assert(Entry.inspect().source=="bak")
	assert(Disk.Atomic.stage(Disk.RUN+".tmp",Future)==OK)
	assert(Entry.inspect().error==ERR_FILE_UNRECOGNIZED)
	assert(DirAccess.remove_absolute(Disk.RUN+".tmp")==OK)
	var shell = await test_launch()
	while shell.pending.is_empty(): await process_frame
	var prior: int = shell.generation
	shell.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(Disk.Atomic.stage(Disk.RUN,Old)==OK)
	for i in 4: await process_frame
	assert(current_scene == shell and shell.suspended and shell.generation>prior)
	shell.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	while is_instance_valid(shell) and shell.phase != shell.Phase.LIVE:
		assert(shell.phase != shell.Phase.ERROR)
		await process_frame
	for i in 8: await process_frame
	assert(current_scene.stage==3 and current_scene.xp==51 and current_scene.quality==2)
	assert(current_scene.hero.position.distance_to(current_scene.points[2])<1)
	assert(FileAccess.get_file_as_string(Disk.RUN)==Old)
	assert(arrivals==1 and skipped==4)
	print("RESUME ",current_scene.hero.position," stage=",current_scene.stage," arrivals=",arrivals)
	unload_current_scene()
	# Fixed-fps teardown can outrun the audio mixing thread. Outside measured timing.
	OS.delay_msec(120)
	for i in 8: await process_frame
	assert(get_node_count()==1 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
	print("PASS blocked slots, backup, generation, suspend, skip, legacy entry, teardown")
	quit()
