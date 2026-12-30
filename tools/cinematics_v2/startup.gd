extends SceneTree
## CPU-side first process only. A real input changes the same camera yaw on both copies.
var start:int
var game
func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--cine-test") or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func ms():
	return (Time.get_ticks_usec()-start)/1000.

func run():
	seed(223707)
	root.disable_3d=true
	start=Time.get_ticks_usec()
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	var parsed=ms()
	await scene_changed
	game=current_scene
	var ready=ms()
	var d=game.get_node_or_null("CutsceneDirector")
	await process_frame
	var first=ms()
	var requested=first
	var wait=0
	var accepted=first
	if d:
		for i in 5:
			if d.mode=="intro": break
			await process_frame
		accepted=ms()
		assert(d.mode=="intro")
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_ENTER
		key.pressed=true
		root.push_input(key,true)
		assert(d.mode=="menu")
		requested=ms()
		root.push_input(key,true)
		for j in 170:
			if d.mode=="": break
			await process_frame
			wait+=1
		assert(d.mode=="" and game.ui.visible)
	var before:float=game.yaw
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(12,0)
	root.push_input(motion,true)
	assert(not is_equal_approx(before,game.yaw) and game.ready_to_play)
	print("ENTRY ",JSON.stringify({"director":d!=null,"pack_ms":parsed,"ready_ms":ready,"first_process_ms":first,
		"input_ms":ms(),"first_action_ms":accepted,"request_ms":requested,"descent_ticks":wait,"hidden_city_load_ms":maxf(0.,ready-accepted),"roots":root.get_child_count()}))
	current_scene.queue_free()
	for i in 16: await process_frame
	assert(get_node_count()==1)
	print("PASS entry")
	quit()
