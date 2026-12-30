extends SceneTree
## A compatible primary can coexist with a newer build's staged or backup file.
const World = preload("res://native/world_state.gd")
const Disk = preload("res://native/release/profile.gd")
const Atomic = preload("res://native/release/atomic.gd")

func _initialize():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	call_deferred("run")

func snapshot(path: String) -> Array:
	var files := []
	for ext in ["",".bak",".tmp",".original"]:
		var file: String = path+ext
		files.append(FileAccess.get_file_as_bytes(file) if FileAccess.file_exists(file) else null)
	return files

func run():
	var errors := 0
	for ext in ["",".bak",".tmp"]:
		var cfg := ConfigFile.new()
		cfg.set_value("run","stage",3)
		var profile: String = "user://version.cfg"+ext
		assert(Disk.write(cfg,profile)==OK)
		assert(Atomic.stage(profile+ext,"; negrWinter profile v12\n[run]\nstage=6\n")==OK)
		var before := snapshot(profile)
		var accepted := Disk.write(cfg,profile)==OK
		var same := before==snapshot(profile)
		print("VERSION profile",ext," accepted=",accepted," intact=",same)
		errors += int(accepted or not same)
		var w := World.new()
		w.save_slot = "future"+ext
		assert(w.save_world())
		var sector := w._save_path()
		var future: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sector))
		future.version=12
		assert(Atomic.stage(sector+ext,JSON.stringify(future))==OK)
		before = snapshot(sector)
		accepted = w.save_world()
		same = before==snapshot(sector)
		print("VERSION sector",ext," accepted=",accepted," intact=",same)
		errors += int(accepted or not same)
		w.free()
	if not errors: print("PASS incompatible generations are read-only")
	quit(int(errors>0))
