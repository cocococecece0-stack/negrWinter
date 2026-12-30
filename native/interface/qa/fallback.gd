extends SceneTree
const Contract=preload("survey_contract.gd")
func _initialize(): call_deferred("run")
func run():
	root.disable_3d=true
	var args:=OS.get_cmdline_user_args()
	assert("--disposable" in args and "--interactive" in args)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 8: await process_frame
	var hub=current_scene.ui.hub
	var stale:bool="--expect-stale" in args
	for attempt in 2:
		hub.go("world")
		for i in 4: await process_frame
		var board=hub.preview.board
		assert(board.fallback==stale and board.count>1000)
		assert((board.plate==null)==stale)
		assert(board.basin.material_override.get_shader_parameter("base_only")==stale)
		assert(Contract.passes==1 and Contract.diagnostic.is_empty()!=stale)
		hub.go("title")
		for i in 3: await process_frame
	print("GUARD_PASS fallback=",stale," source checks=",Contract.passes)
	current_scene.music.stop()
	await create_timer(.18,true,false,true).timeout
	current_scene.queue_free()
	for i in 5: await process_frame
	quit()
