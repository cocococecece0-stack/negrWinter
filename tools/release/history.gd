extends SceneTree
const World = preload("res://native/world_state.gd")
const Atomic = preload("res://native/release/atomic.gd")

func _initialize():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	call_deferred("run")

func run():
	var w := World.new()
	root.add_child(w)
	w.save_slot = "qa_overflow"
	w.history_limit = 1
	w.states.wall = {"health":10.,"destroyed":false}
	assert(w.damage("wall",1.))
	assert(w.save_world())
	var path := w._save_path()
	var broken: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	broken.events[0].erase("after")
	assert(Atomic.stage(path,JSON.stringify(broken))==OK)
	assert(w.load_world())
	var recovered := w.recovered_backup
	print("RECOVERY ",recovered)
	assert(w.damage("wall",1.))
	assert(recovered and w.states.wall.health==8. and w.baseline.wall.health==9.)
	assert(w.rewind_object("wall") and w.states.wall.health==9.)
	print("PASS rollover after recovery")
	quit()
