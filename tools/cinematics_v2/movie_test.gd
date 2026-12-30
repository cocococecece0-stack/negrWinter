extends SceneTree
## The logo is opaque. Exclude the invisible 3D pass during this short offline probe.
func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--cine-test") or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func run():
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	var director=current_scene.get_node("CutsceneDirector")
	for i in 6: await process_frame
	assert(director.mode=="intro")
	print("INTRO MOVIE ",root.size," ",RenderingServer.get_current_rendering_method()," ",AudioServer.get_driver_name())
	for i in 94: await process_frame
	assert(director.mode=="intro")
	director.stop()
	current_scene.queue_free()
	for i in 12: await process_frame
	print("PASS movie intro")
	quit()
