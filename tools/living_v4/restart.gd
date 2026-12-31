extends SceneTree
## Called only by restart.py in a private scratch directory. The test never
## selects, rotates or deletes a real slot, including on assertion failure.
const World=preload("res://native/world_state.gd")
const Life=preload("res://native/living_v4/life.gd")
const C=Life.C
func _initialize(): call_deferred("_verify")

func _verify():
	var args:=OS.get_cmdline_user_args()
	var root_path:=OS.get_environment("XDG_DATA_HOME")
	assert(OS.is_debug_build() and "--disposable" in args and root_path.get_file().begins_with("campaign-w5-restart-"))
	assert(FileAccess.file_exists(root_path+"/OWNED") and ProjectSettings.globalize_path("user://").begins_with(root_path+"/"))
	var turn:=int(args[-1])
	var w:=World.new()
	w.save_slot="w5_disposable"
	root.add_child(w)
	var path:=w._save_path()
	if not turn:
		assert(not FileAccess.file_exists(path))
		w.progress.keep="PR92"
		assert(w.save_world())
		w.causal_enabled=true
		var item:=C.command("item","gift.bread","MOROZOV","test.bread")
		var response:=C.command("choice","life.alina.meet","MOROZOV","test.walk")
		response.visibility="private"
		var family:=C.command("choice","life.alina.dinner","MOROZOV","test.dinner",1,["@1"],"all")
		family.echo=true
		assert(w.causal.transaction([item,response,family]).ok)
		assert(w.causal.pin("gift.bread"))
		w.create_checkpoint()
		assert(w.save_world())
	else:
		assert(w.load_world() and w.progress.keep=="PR92")
		assert(w.causal_enabled and w.causal.get_projection("item","gift.bread").value==1)
		assert(w.causal.get_projection("choice","life.alina.dinner").count==1)
		assert(w.causal.submit_command(C.command("item","gift.bread","MOROZOV","test.bread")).duplicate)
		assert(w.causal.seq==3 and w.causal.anchors.size()==1)
		assert(FileAccess.file_exists(path+".original") and FileAccess.file_exists(path+".bak"))
		if turn in [2,4,6,8]:
			var original:=FileAccess.get_file_as_string(path+".bak")
			var trash:=FileAccess.open(path,FileAccess.WRITE)
			trash.store_string("{")
			trash.close()
			assert(w.load_world() and w.recovered_backup and w.save_world())
			assert(original==FileAccess.get_file_as_string(path+".bak"))
		if turn==10:
			var payload:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
			payload.causal_v4.schema_revision+=1
			var raw:=JSON.stringify(payload)
			var stage:=FileAccess.open(path+".tmp",FileAccess.WRITE)
			stage.store_string(raw)
			stage.close()
			assert(not w.save_world() and w.incompatible_slot and FileAccess.get_file_as_string(path+".tmp")==raw)
		else: assert(w.save_world())
	print("W5_RESTART_PASS process=",turn," seq=",w.causal.seq," anchored=",w.causal.anchors.size())
	w.free()
	quit()
