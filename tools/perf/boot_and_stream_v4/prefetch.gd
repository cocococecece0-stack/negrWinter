extends SceneTree
func _initialize():
	if OS.get_environment("BOOT_FIXTURE").is_empty() or not OS.get_user_data_dir().begins_with(OS.get_environment("BOOT_FIXTURE")+"/"):
		quit(2)
		return
	run.call_deferred()

func run():
	var on: bool = OS.get_cmdline_user_args().has("--boot-warmup")
	seed(9901)
	assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
	while not current_scene or current_scene.scene_file_path != "res://native/main.tscn": await process_frame
	for i in 8: await process_frame
	var host=current_scene.get_node("MediaBudget")
	assert(host.warmup==on)
	var weak:WeakRef=weakref(host)
	current_scene.command(KEY_M)
	assert(current_scene.ui.menu=="map")
	for i in 120: await process_frame
	if on:
		for i in 400:
			if host.issued == 3 and host.in_flight.is_empty(): break
			await process_frame
	print("MAP issued=",host.issued," held=",host.records.size()," estimate=",host.bytes)
	assert(host.issued == (3 if on else 0))
	if on: assert(host.records.size()==3 and host.in_flight.is_empty())
	var start := Time.get_ticks_usec()
	current_scene.command(KEY_8)
	assert(current_scene.entering_morozov)
	await scene_changed
	var elapsed := Time.get_ticks_usec()-start
	assert(current_scene.has_node("Mission") and current_scene.districts.tiles.size()==25)
	for i in 10: await process_frame
	assert(not weak.get_ref())
	host=current_scene.get_node("MediaBudget")
	assert(not host.hint_region("BAD",false,true))
	assert(not host.hint_region("XINHAI",false,false))
	assert(host.hint_region("NOCTIS",false,true))
	host._sample()
	assert(host.in_flight.is_empty())
	assert(host.hint_region("XINHAI",true,true))
	for i in 180:
		await process_frame
		if not host.records.is_empty(): break
	assert(host.records.has("res://assets/audio/cinematics_v2/canal_night.ogg"))
	host.notification(Node.NOTIFICATION_OS_MEMORY_WARNING)
	assert(not host.hint_region("XINHAI",false,true))
	assert(host.records.is_empty() and current_scene.districts.tiles.size()==25 and current_scene.player.is_physics_processing())
	print("PASS map to simulation ",elapsed," us warnings=",host.warnings," active=",current_scene.districts.tiles.size())
	unload_current_scene()
	# Fixed-fps teardown can outrun the audio mixing thread. Outside measured timing.
	OS.delay_msec(120)
	for i in 8: await process_frame
	quit()
