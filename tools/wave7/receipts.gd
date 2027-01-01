extends SceneTree
const S=preload("res://native/interface/session.gd")
const Entry=preload("res://native/core/boot/entry.gd")
const W=S.World
const A=W.Atomic
const P=S.DiskProfile
const J=S.Journey

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or not "--disposable" in OS.get_cmdline_user_args():
		quit(2)
		return
	var w:=W.new()
	w.causal_enabled=true
	var run:=S.path(0)
	var path:=w._save_path()
	var cfg:=ConfigFile.new()
	cfg.set_value("run","stage",2)
	var text:=P.encode(cfg)
	# Interrupt the very first save after sector publication and before first profile rename.
	assert(A.stage(run+J.STAGED,text)==OK and A.stage(run+".tmp",text)==OK)
	w.extra_fields[J.KEY]={"version":1,"run":run.get_file(),"from":"-","to":text.sha256_text()}
	w.extra_fields.resume_scene_v5="ATLAS"
	assert(w.save_world())
	var first:=Entry.active_header()
	assert(first.error==OK and first.state=="ok" and not first.world)
	assert(not FileAccess.file_exists(run))
	assert(S.load_profile(cfg) and S.load_profile(cfg) and cfg.get_value("run","stage")==2)
	assert(not FileAccess.file_exists(run+J.STAGED))
	var before:=Entry.active_header()
	assert(w.save_world() and before.revision!=Entry.active_header().revision)
	# Ensure all future siblings lock out even a perfectly valid primary.
	for suffix in [".bak",".tmp",".journey",".journey.tmp",".bak.tmp",".original.tmp"]:
		var future:="; negrWinter profile v99\n"
		assert(A.stage(run+suffix,future)==OK)
		assert(S.inspect(0).state=="incompatible" and Entry.active_header().error==ERR_FILE_UNRECOGNIZED)
		assert(P.write(cfg,run)==ERR_FILE_UNRECOGNIZED and FileAccess.get_file_as_string(run+suffix)==future)
		assert(DirAccess.remove_absolute(run+suffix)==OK)
	cfg.set_value("run","stage",3)
	assert(J.commit(w,cfg,run))
	var newest:=FileAccess.get_file_as_string(run)
	var hash:=J.digest(path)
	# A missing prepared run cannot pair yesterday's profile with today's sector.
	assert(A.stage(run,text)==OK and S.inspect(0).state=="broken")
	assert(A.stage(run+J.STAGED,"bad")==OK and S.inspect(0).state=="broken")
	assert(A.stage(run+J.STAGED,newest)==OK and S.load_profile(cfg))
	assert(cfg.get_value("run","stage")==3 and J.digest(path)==hash)
	# Actual profile picker recovery. A stale selection cannot choose a different
	# file. A fresh confirmation copies a consistent pair to another slot.
	assert(w.save_world())
	assert(A.stage(path,"torn")==OK)
	var record:=S.inspect(0)
	assert(record.state=="backup")
	var backup:=J.digest(path+".bak")
	cfg.set_value("run","xp",721)
	assert(P.write(cfg,run)==OK)
	assert(S.recover(record)==-1 and S.vacant()==1)
	assert(S.recover(S.inspect(0))==1)
	assert(FileAccess.get_file_as_string(path)=="torn" and J.digest(path+".bak")==backup)
	assert(S.select(1) and S.load_profile(cfg) and cfg.get_value("run","xp")==721)
	assert(Entry.active_header().slot==1 and S.select(0) and S.inspect(0).state=="backup")
	assert(S.select(1) and S.load_profile(cfg) and S.cache.id==1)
	w.free()
	print("RECEIPTS_PASS first publish, six future siblings, staged mismatch, stamped selection, paired backup, switch")
	quit()
