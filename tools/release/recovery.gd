extends SceneTree
const World = preload("res://native/world_state.gd")
const Disk = preload("res://native/release/profile.gd")
const Atomic = preload("res://native/release/atomic.gd")

func _initialize(): call_deferred("run")

func run():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var world := World.new()
	world.save_slot = "recovery_test"
	root.add_child(world)
	var path := world._save_path()
	var mode := OS.get_cmdline_user_args()[-1]
	if mode in ["stage","rotate","commit"]:
		world.progress = {"generation":1}
		assert(world.save_world())
		var previous := FileAccess.get_file_as_string(path)
		var next: Dictionary = JSON.parse_string(previous)
		next.progress.generation = 2
		# Observe the production transaction, never reimplement its renames.
		var observe := func(phase: String):
			if phase!=mode: return
			print("CRASH_WINDOW ",phase)
			while true: OS.delay_msec(100)
		var result := Atomic.store(path,JSON.stringify(next),previous,observe)
		push_error("writer failed to stop at "+mode+": "+error_string(result))
		quit(1)
		return
	if mode.begins_with("recover"):
		var cut := OS.get_cmdline_user_args()[-2]
		assert(FileAccess.file_exists(path+".tmp")==(cut!="commit"))
		assert(FileAccess.file_exists(path+".bak")==(cut!="stage"))
		if cut!="commit": assert(JSON.parse_string(FileAccess.get_file_as_string(path+".tmp")).progress.generation==2)
		if cut!="stage": assert(JSON.parse_string(FileAccess.get_file_as_string(path+".bak")).progress.generation==1)
		print("ON_DISK primary=",FileAccess.file_exists(path)," bak=",FileAccess.file_exists(path+".bak")," tmp=",FileAccess.file_exists(path+".tmp"))
		assert(world.load_world())
		assert(world.progress.generation==int(mode.right(1)))
		print("PASS interrupted writer ",mode)
		quit()
		return
	assert(not world.load_world())
	world.progress = {"stage":1,"opaque":{"source":"legacy"}}
	world.extra_fields["extension"] = {"untouched":[7,11]}
	assert(world.save_world())
	var valid := FileAccess.get_file_as_string(path)
	assert(DirAccess.rename_absolute(path,path+".tmp")==OK)
	assert(world.load_world() and FileAccess.file_exists(path))
	world.progress.stage = 2
	assert(world.save_world())
	assert(Atomic.stage(path,"{broken")==OK)
	assert(world.load_world() and world.recovered_backup and world.progress.stage==1)
	assert(world.save_world() and FileAccess.get_file_as_string(path+".bak")==valid)
	var bad: Dictionary = JSON.parse_string(valid)
	bad.states["untrusted"] = {"health":[]}
	assert(Atomic.stage(path,JSON.stringify(bad))==OK)
	assert(world.load_world() and world.recovered_backup)
	assert(world.extra_fields.extension.untouched[1]==11)
	world.begin_batch()
	var wall := Node3D.new()
	root.add_child(wall)
	world.register_object("wall",wall)
	for i in 1400: assert(world.set_object_state("wall",{"health":float(i),"destroyed":false}))
	world.end_batch()
	assert(world.load_world() and world.events.size()==512)
	assert(world.next_event_id==1401 and world.progress.opaque.source=="legacy")
	assert(world.rewind_object("wall") and world.states.wall.health==1398)
	world.rewind_sector()
	assert(world.events.is_empty())
	var future: Dictionary = JSON.parse_string(valid)
	future.version=2
	assert(Atomic.stage(path,JSON.stringify(future))==OK)
	assert(not world.load_world() and not world.save_world())
	assert(JSON.parse_string(FileAccess.get_file_as_string(path)).version==2)
	var cfg := ConfigFile.new()
	cfg.set_value("run","stage",4)
	cfg.set_value("run","pacific",{"p":Vector3(10,.05,6)})
	assert(cfg.save(Disk.RUN)==OK)
	assert(Disk.read(cfg)==OK)
	cfg.set_value("run","stage",5)
	assert(Disk.write(cfg)==OK)
	var full := FileAccess.get_file_as_string(Disk.RUN)
	assert(Atomic.stage(Disk.RUN,full.left(full.length()-10))==OK)
	assert(Disk.read(cfg)==OK and cfg.get_value("run","stage")==4)
	assert(cfg.get_value("run","pacific").p.is_equal_approx(Vector3(10,.05,6)))
	assert(Atomic.stage(Disk.RUN,"[run]\nstage=22\n")==OK)
	assert(Disk.read(cfg)==OK and cfg.get_value("run","stage")==4)
	assert(Disk.write(cfg)==OK)
	print("PASS recovery, bounded history, metadata, old cfg, truncation, schema protection")
	quit()
