extends SceneTree
const W=preload("res://native/world_state.gd")

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or not "--disposable" in OS.get_cmdline_user_args():
		quit(2)
		return
	var a:=W.new()
	a.causal_enabled=true
	a.progress={"note":"first"}
	assert(a.save_world())
	var file:=a._save_path()
	var reader:=W.new()
	var attempts:=[]
	reader.timeline_loaded.connect(func(): attempts.append([reader.save_world(), reader.load_world()]))
	assert(reader.load_world() and attempts==[[false,false]])
	# A cloud restore or manual recovery can replace an equally old generation.
	var row:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(file))
	row.progress.note="other"
	row.erase("save_sha256")
	var other:=W.Sector.encode(row,1)
	assert(W.Atomic.stage(file,other)==OK)
	assert(not reader.save_world() and not a.save_world())
	assert(FileAccess.get_file_as_string(file)==other)
	assert(a.load_world() and a.progress.note=="other" and a.save_world())
	for n in 12:
		a.progress.index=n
		assert(a.save_world() and a._verified.size()<=3)
	var text:=FileAccess.get_file_as_string(file)
	var changed:=text.replace("other","rival")
	assert(text!=changed and W.Atomic.stage(file,changed)==OK)
	assert(a.load_world() and a.recovered_backup and a.progress.index==10)
	assert(a.save_world() and a.load_world() and a.progress.index==10)
	var saved:=FileAccess.get_file_as_string(file)
	assert(W.Atomic.stage(file+".tmp",saved)==OK)
	for ext in ["",".bak"]: assert(W.Atomic.stage(file+ext,"broken")==OK)
	assert(reader.load_world() and reader.progress.index==10)
	assert(FileAccess.get_file_as_string(file+".damaged")=="broken" and FileAccess.get_file_as_string(file)==saved)
	assert(not FileAccess.file_exists(file+".tmp"))
	a.free()
	reader.free()
	print("GENERATIONS_PASS reentry, same-generation replacement, bounded validation, stale checksum, unreadable primary preserved")
	quit()
