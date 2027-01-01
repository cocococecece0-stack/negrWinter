extends RefCounted
## One Atlas commit point. A prepared run is invisible until its hash is named
## by the committed sector. Recovery never follows a path supplied by JSON.
const Profile=preload("../../release/profile.gd")
const Atomic=Profile.Atomic
const KEY="journey_commit_v6"
const STAGED=".journey"

static func digest(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "-"

static func requires_stage(path:String,sector:Dictionary)->bool:
	var row=sector.get(KEY)
	if not row is Dictionary or row.get("version")!=1 or row.get("run")!=path.get_file(): return false
	return row.get("from")!=row.get("to") and row.get("from")==digest(path)

static func pending(path:String,sector:Dictionary)->bool:
	var row=sector.get(KEY)
	if not row is Dictionary or row.get("version")!=1 or row.get("run")!=path.get_file(): return false
	var stage:=path+STAGED
	if not FileAccess.file_exists(stage): return false
	if row.get("from")!=digest(path) or row.get("to")!=digest(stage): return false
	return Profile._valid(FileAccess.get_file_as_string(stage))

static func finish(path:String,cfg:ConfigFile,observer:=Callable())->Error:
	var stage:=path+STAGED
	var text:=FileAccess.get_file_as_string(stage)
	if not Profile._valid(text): return ERR_FILE_CORRUPT
	cfg.clear()
	if cfg.parse(text)!=OK: return ERR_FILE_CORRUPT
	var result:=Profile.publish(text,path,observer)
	if result==OK and digest(path)==text.sha256_text():
		DirAccess.remove_absolute(stage)
	return result

static func commit(world,cfg:ConfigFile,path:String,observer:=Callable())->bool:
	if world.transient or world.batch_depth or world.incompatible_slot or world.has_meta("ticket_read_only"): return false
	var text:=Profile.encode(cfg)
	if not Profile._valid(text) or Profile.check(path)!=OK: return false
	var stage:=path+STAGED
	if FileAccess.file_exists(stage+".tmp") and Profile._future(FileAccess.get_file_as_string(stage+".tmp")): return false
	var prior=world.extra_fields.get(KEY)
	if FileAccess.file_exists(stage):
		var old:=world._read_valid_save(world._save_path()) as Dictionary
		if requires_stage(path,old) and (not pending(path,old) or finish(path,ConfigFile.new())!=OK): return false
		if FileAccess.file_exists(stage) and Profile._future(FileAccess.get_file_as_string(stage)): return false
	var before:=digest(path)
	if Atomic.replace(stage,text)!=OK: return false
	if observer.is_valid(): observer.call("prepare")
	world.extra_fields[KEY]={"version":1,"from":before,"to":text.sha256_text(),"run":path.get_file()}
	if before!=digest(path) or not world.save_world(observer):
		if prior==null: world.extra_fields.erase(KEY)
		else: world.extra_fields[KEY]=prior
		return false
	# An interrupted materialisation is replayable. The committed sector
	# remains authoritative and holds the hash of the exact prepared bytes.
	if digest(path)!=before: return false
	var hook:=Callable()
	if observer.is_valid(): hook=func(phase): observer.call("profile_"+phase)
	return finish(path,ConfigFile.new(),hook)==OK
