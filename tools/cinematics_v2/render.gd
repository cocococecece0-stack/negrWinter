extends SceneTree
## A few independent stills from the actual game, no offscreen replacement set.
func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--cine-test") or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func take(id:String):
	print("DRAW ",id," ",root.size)
	RenderingServer.force_draw(false)
	var shot:=root.get_texture().get_image()
	var visible:=Viewport.RENDER_INFO_TYPE_VISIBLE
	print("CAPTURE ",id," draws=",root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," prim=",root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	assert(shot and not shot.is_empty() and shot.save_png("res://build/cine/"+id+".png")==OK)

func run():
	seed(223707)
	DirAccess.make_dir_recursive_absolute("res://build/cine")
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 4: await process_frame
	var director=current_scene.get_node("CutsceneDirector")
	assert(director.mode=="intro")
	for i in 45: await process_frame
	take("intro")
	for i in 100: await process_frame
	assert(director.mode=="menu")
	root.disable_3d=false
	await process_frame
	take("menu")
	root.disable_3d=true
	director._button("continue")
	for i in 125: await process_frame
	director=current_scene.get_node("CutsceneDirector")
	assert(director.key=="arrival")
	for pair in [[3.5,"yard"],[13.2,"window"]]:
		director.seek(pair[0])
		root.disable_3d=false
		await process_frame
		take(pair[1])
		root.disable_3d=true
	director.stop("skip")
	current_scene.queue_free()
	for i in 18: await process_frame
	print("PASS render")
	quit()
