extends SceneTree
const Session=preload("res://native/interface/session.gd")
const Entry=preload("res://native/core/boot/entry.gd")
const Ticket=preload("res://native/campaign/slots.gd")
const W=Session.World
const Disk=W.Atomic
const C=W.CausalDisk.C

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or "--disposable" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("run")

func run():
	var world:=W.new()
	var file:=world._save_path()
	assert(not FileAccess.file_exists(file))
	world.progress={"stage":2,"unknown":{"v":17},"fraction":.98765432}
	world.extra_fields.future_label="kept"
	assert(world.save_world())
	var old:=FileAccess.get_file_as_string(file)
	assert(not old.contains("save_version") and world.load_world())
	world.causal_enabled=true
	assert(world.causal.submit_command(C.command("item","card","MOROZOV","issued")).ok)
	assert(world.save_world() and world.save_generation==1)
	assert(old==FileAccess.get_file_as_string(file+".original"))
	var one:=FileAccess.get_file_as_string(file)
	var v=JSON.parse_string(one)
	assert(v.version==1 and v.save_version==3 and v.future_label=="kept")
	var stale:=W.new()
	assert(stale.load_world())
	world.progress.stage=3
	assert(world.save_world() and world.save_generation==2)
	var two:=FileAccess.get_file_as_string(file)
	assert(not stale.save_world() and two==FileAccess.get_file_as_string(file))
	stale.free()
	# A valid JSON edit with the old digest must not be applied, even outside causal_v4.
	var edited=JSON.parse_string(two)
	edited.progress.stage=100
	assert(Disk.stage(file,JSON.stringify(edited))==OK)
	var seen:=[]
	world.timeline_loaded.connect(func(): seen.append([int(world.progress.stage),world.save_generation,world.causal.seq]))
	assert(world.load_world() and world.recovered_backup)
	assert(seen==[[2,1,1]])
	assert(world.progress.unknown.v==17 and world.save_world())
	for ext in [".tmp",".bak",""]:
		var before:=FileAccess.get_file_as_string(file)
		edited.save_version=99
		var future:=JSON.stringify(edited)
		assert(Disk.stage(file+ext,future)==OK)
		assert(Entry.slot_header(0).error==ERR_FILE_UNRECOGNIZED and Session.inspect(0).state=="incompatible")
		var locked:=W.new()
		Ticket.protect(locked)
		assert(locked.transient and locked.has_meta("ticket_read_only"))
		locked.free()
		assert(not world.save_world() and future==FileAccess.get_file_as_string(file+ext))
		assert(Disk.stage(file+ext,before)==OK and world.load_world())
	world.free()
	# No committed predecessor. Recovery copies validated data and leaves the original intact.
	var path:String=file.replace("slot_01","slot_02")
	assert(DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK)
	assert(Disk.stage(path+".tmp",one)==OK)
	var state:=Session.inspect(1)
	assert(state.state=="backup" and Entry.slot_header(1).state=="backup" and Session.vacant()==2)
	assert(Session.recover(state)==2 and FileAccess.get_file_as_string(path+".tmp")==one)
	var copy:=W.new()
	copy.save_slot=Session.slot(2)
	assert(copy.load_world() and not copy.recovered_backup and copy.causal.get_projection("item","card").value==1)
	copy.free()
	print("W5_SLOTS_PASS v1 -> save_version=3, stale writer, progress checksum, load publication, 3 future siblings, staged recovery")
	quit()
