extends SceneTree
const S=preload("res://native/interface/session.gd")
const W=S.World
const Profile=S.DiskProfile

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or "--disposable" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var a:=W.new()
	a.causal_enabled=true
	var path:=a._save_path()
	assert(a.save_world())
	var b:=W.new()
	assert(b.load_world())
	assert(a.save_world() and a.save_world())
	assert(DirAccess.rename_absolute(path,path+".detached")==OK)
	var old:=FileAccess.get_sha256(path+".bak")
	assert(not b.save_world(),"a stale generation must not replace the sole valid backup")
	assert(old==FileAccess.get_sha256(path+".bak") and not FileAccess.file_exists(path))
	assert(b.load_world() and b.recovered_backup and b.save_world())
	b.save_slot="slot_02"
	assert(not b.save_world() and not FileAccess.file_exists(b._save_path()))
	a.free()
	b.free()
	var live:=W.new()
	live.save_slot=S.slot(3)
	live.causal_enabled=true
	var file:=S.path(3)
	var cfg:=ConfigFile.new()
	assert(cfg.parse("[run]\nstage=2\n")==OK and S.Journey.commit(live,cfg,file))
	var current:=FileAccess.get_file_as_string(file)
	assert(Profile._valid(current) and not Profile._valid(current.replace("stage=2","stage=4")))
	assert(Profile._valid(Profile.HEAD+"[run]\nstage=2\n"+Profile.END))
	var digest:=FileAccess.get_sha256(live._save_path())
	cfg.set_value("run","stage",4)
	var staged:=live._save_path()+".tmp"
	var future:='{"version":1,"save_version":48}'
	assert(W.Atomic.stage(staged,future)==OK and not S.Journey.commit(live,cfg,file))
	assert(FileAccess.get_file_as_string(staged)==future and FileAccess.get_file_as_string(file)==current)
	assert(FileAccess.get_sha256(live._save_path())==digest)
	live.free()
	print("PAIRED_PASS stale, missing primary, path isolation, v1, checksum, future sector refuses both writes")
	quit()
