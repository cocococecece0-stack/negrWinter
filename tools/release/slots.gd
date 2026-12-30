extends SceneTree
## Only disposable slots. Each reader is a fresh WorldState, as on scene entry.
const World = preload("res://native/world_state.gd")
const Disk = preload("res://native/release/profile.gd")
const Atomic = preload("res://native/release/atomic.gd")
var failed := false

func check(ok: bool, label: String):
	print("CHECK ",label," ",ok)
	if not ok: failed = true

func _initialize():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	call_deferred("run")

func run():
	var args := OS.get_cmdline_user_args()
	if args.has("--fixture"):
		var probe := World.new()
		probe.save_slot = "qa_input"
		var path := probe._save_path()
		assert(DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK)
		assert(DirAccess.copy_absolute(args[-1],path)==OK)
		check(probe.load_world(),"supplied fixture load")
		probe.free()
	var paths := []
	var originals := []
	for i in 6:
		var w := World.new()
		w.save_slot = "qa_slot_%02d" % i
		assert(not w.load_world())
		w.states["door"] = {"health":100.,"destroyed":false}
		w.progress = {"items":["key",i],"clue":"ticket-%d" % i}
		assert(w.save_world())
		paths.append(w._save_path())
		originals.append(FileAccess.get_file_as_string(w._save_path()))
		w.free()
	for lap in 3:
		for i in [5,0,4,1,3,2]:
			var w := World.new()
			w.save_slot = "qa_slot_%02d" % i
			assert(w.load_world() and w.progress.items[1]==i and w.progress.clue=="ticket-%d" % i)
			assert(w.states.door.health==100.-lap and w.damage("door",1.))
			w.free()
	var w := World.new()
	w.save_slot = "qa_slot_00"
	var p := w._save_path()
	var neighbor := FileAccess.get_file_as_bytes(paths[1])
	check(FileAccess.file_exists(p+".original") and FileAccess.get_file_as_string(p+".original")==originals[0],"preserve first migrated bytes")
	assert(Atomic.stage(p,"{broken")==OK and w.load_world() and w.recovered_backup)
	assert(w.states.door.health==98. and w.rewind_object("door"))
	assert(w.load_world() and w.states.door.health==99. and w.progress.clue=="ticket-0")
	var old := FileAccess.get_file_as_bytes(p)
	var bak := FileAccess.get_file_as_bytes(p+".bak")
	w.states.door.health = []
	check(not w.save_world() and w.save_failed and old==FileAccess.get_file_as_bytes(p) and bak==FileAccess.get_file_as_bytes(p+".bak"),"reject invalid live world before rotation")
	check(FileAccess.get_file_as_bytes(paths[1])==neighbor,"neighbor intact")
	w.free()
	var interrupted := World.new()
	interrupted.save_slot = "qa_slot_04"
	var primary := interrupted._save_path()
	var staged := FileAccess.get_file_as_string(primary)
	assert(Atomic.stage(primary+".tmp",staged)==OK)
	assert(Atomic.stage(primary,"{broken")==OK)
	assert(Atomic.stage(primary+".bak","{broken")==OK)
	assert(interrupted.load_world() and interrupted.progress.items[1]==4)
	assert(FileAccess.get_file_as_string(primary)==staged and not FileAccess.file_exists(primary+".tmp"))
	interrupted.free()
	var profile := "user://qa-profile.cfg"
	var tmp := "user://qa-tmp.cfg"
	var source := "[run]\nstage=3\n"
	assert(Atomic.stage(tmp,"[run]\nstage=42\n")==OK)
	assert(Atomic.stage(tmp+".bak","[run]\nstage=44\n")==OK)
	assert(Atomic.stage(tmp+".tmp",source)==OK)
	var recovered := ConfigFile.new()
	assert(Disk.read(recovered,tmp)==OK and recovered.get_value("run","stage")==3)
	assert(FileAccess.get_file_as_string(tmp)==source and not FileAccess.file_exists(tmp+".tmp"))
	assert(Atomic.stage(tmp+".tmp","[run]\nstage=7\n")==OK)
	assert(Disk.read(recovered,tmp)==OK and recovered.get_value("run","stage")==3)
	assert(Atomic.stage(tmp+".bak","[run]\nstage=4\n")==OK)
	assert(Atomic.stage(tmp,"[run]\nstage=44\n")==OK)
	assert(Disk.read(recovered,tmp)==OK and recovered.get_value("run","stage")==4)
	var cfg := ConfigFile.new()
	cfg.set_value("run","stage",3)
	assert(cfg.save(profile)==OK)
	var legacy := FileAccess.get_file_as_string(profile)
	for stage in [4,5,6]:
		cfg.set_value("run","stage",stage)
		assert(Disk.write(cfg,profile)==OK)
	check(FileAccess.file_exists(profile+".original") and FileAccess.get_file_as_string(profile+".original")==legacy,"preserve original cfg")
	assert(Atomic.stage(profile,"[unknown]\nfoo=1\n")==OK)
	check(Disk.read(cfg,profile)==OK and cfg.get_value("run","stage",-1)==5,"wrong schema falls back")
	assert(Atomic.stage(profile,"; negrWinter profile v2\n[run]\nstage=4\n")==OK)
	check(Disk.read(cfg,profile)!=OK and Disk.write(cfg,profile)!=OK,"future profile untouched")
	if not failed: print("PASS six isolated slots, rollback, invalid write and migrations")
	quit(int(failed))
