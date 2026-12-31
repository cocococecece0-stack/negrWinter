extends SceneTree
const World=preload("res://native/world_state.gd")
const Disk=World.CausalDisk
const C=Disk.C

func reader():
	var w:=World.new()
	w.save_slot="wave4_scratch"
	root.add_child(w)
	return w

func put(file:String,text:String):
	var f:=FileAccess.open(file,FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _initialize(): call_deferred("verify")
func verify():
	assert("--disposable" in OS.get_cmdline_user_args() and OS.get_environment("XDG_DATA_HOME")!="")
	var w=reader()
	var path:String=w._save_path()
	assert(not FileAccess.file_exists(path))
	w.progress["unrelated"]="preserved"
	assert(w.save_world())
	var legacy:=FileAccess.get_file_as_string(path)
	assert(not Disk.FIELD in legacy)
	assert(w.load_world())
	w.causal_enabled=true
	w.causal.submit_command(C.command("balance","wallet","MOROZOV","pay",470))
	w.create_checkpoint()
	w.causal.submit_command(C.command("balance","wallet","AURELIA","fare",-40))
	w.causal.submit_command(C.command("item","ticket.17","AURELIA","issued"))
	assert(w.causal.pin("ticket.17"))
	assert(w.save_world())
	assert(FileAccess.get_file_as_string(path+".original")==legacy)
	for i in 10:
		w.free()
		w=reader()
		assert(w.load_world() and w.causal.get_projection("balance","wallet").value==430)
		assert(w.causal.get_projection("item","ticket.17").value==1 and w.progress.unrelated=="preserved")
		assert(w.save_world())
	var good:=FileAccess.get_file_as_string(path)
	put(path,good.left(81))
	assert(w.load_world() and w.recovered_backup and w.causal.seq==3)
	assert(w.save_world())
	var data=JSON.parse_string(good)
	data.causal_v4.sha256="broken"
	put(path,JSON.stringify(data))
	assert(w.load_world() and w.recovered_backup and w.causal.seq==3)
	w.restore_checkpoint()
	assert(w.causal.get_projection("balance","wallet").value==470 and w.causal.get_projection("item","ticket.17").value==1)
	assert(w.load_world() and w.causal.generation==2)
	data.causal_v4.schema_revision=80
	var future:=JSON.stringify(data)
	put(path,future)
	assert(not w.load_world() and w.incompatible_slot and not w.save_world())
	assert(FileAccess.get_file_as_string(path)==future)
	w.free()
	print("PASS additive v1, atomic original, carry, 10 restarts, backup, future protection")
	quit()
