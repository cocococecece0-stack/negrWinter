extends RefCounted
const Atomic = preload("atomic.gd")
const RUN := "user://tide.cfg"
const HEAD := "; negrWinter profile v1\n"
const END := "; end profile\n"

const HASH := "; body sha256 "

static func encode(cfg:ConfigFile)->String:
	var body:=cfg.encode_to_text()+"\n"
	return HEAD+HASH+body.sha256_text()+"\n"+body+END

static func _future(text: String) -> bool:
	return text.begins_with("; negrWinter profile ") and not text.begins_with(HEAD)

static func _valid(text: String) -> bool:
	if text.is_empty() or _future(text) or (text.begins_with(HEAD) and not text.ends_with(END)): return false
	if text.begins_with(HEAD+HASH):
		var start:=HEAD.length()+HASH.length()
		var stop:=text.find("\n",start)
		if stop!=start+64 or text.substr(start,64)!=text.substr(stop+1).trim_suffix(END).sha256_text(): return false
	var cfg := ConfigFile.new()
	if cfg.parse(text) != OK: return false
	if not (cfg.has_section("run") or cfg.has_section("graphics")
			or cfg.has_section("audio") or cfg.has_section("touch")): return false
	for key in ["stage","xp","ending"]:
		if not cfg.get_value("run",key,0) is int: return false
	if cfg.get_value("run","stage",0) not in range(8): return false
	if cfg.get_value("run","ending",0) not in range(3): return false
	if not cfg.get_value("run","seals",[]) is Array: return false
	if typeof(cfg.get_value("run","best",0)) not in [TYPE_FLOAT,TYPE_INT]: return false
	if not cfg.get_value("graphics","quality",0) is int: return false
	for key in ["sensitivity","size","alpha"]:
		if not cfg.get_value("touch",key,1) is int: return false
	return true

static func read(cfg: ConfigFile, path := RUN) -> Error:
	for suffix in ["",".bak",".tmp"]:
		var candidate: String = path+suffix
		if not FileAccess.file_exists(candidate): continue
		var text := FileAccess.get_file_as_string(candidate)
		if _future(text): return ERR_FILE_UNRECOGNIZED
		if not _valid(text): continue
		if suffix==".tmp" and DirAccess.rename_absolute(candidate,path)!=OK:
			return ERR_FILE_CANT_WRITE
		cfg.clear()
		return cfg.parse(text)
	return ERR_FILE_NOT_FOUND

static func write(cfg: ConfigFile, path := RUN, observer := Callable()) -> Error:
	return publish(encode(cfg),path,observer)

static func check(path:String)->Error:
	# Check before stage() can truncate a newer writer's .tmp or rotate .bak.
	for ext in [".bak",".tmp",".bak.tmp",".original.tmp",".journey",".journey.tmp"]:
		var other: String = path+ext
		if FileAccess.file_exists(other) and _future(FileAccess.get_file_as_string(other)):
			return ERR_FILE_UNRECOGNIZED
	if FileAccess.file_exists(path):
		var text:=FileAccess.get_file_as_string(path)
		if _future(text): return ERR_FILE_UNRECOGNIZED
		if not _valid(text) and (not FileAccess.file_exists(path+".bak") or not _valid(FileAccess.get_file_as_string(path+".bak"))): return ERR_FILE_CORRUPT
	return OK

static func publish(text:String,path:String,observer:=Callable())->Error:
	if not _valid(text): return ERR_INVALID_DATA
	var status:=check(path)
	if status!=OK: return status
	var previous := ""
	if FileAccess.file_exists(path):
		previous = FileAccess.get_file_as_string(path)
		if _future(previous): return ERR_FILE_UNRECOGNIZED
		if not _valid(previous):
			# Preserve an unreadable profile if even the backup is damaged.
			if not FileAccess.file_exists(path+".bak"): return ERR_FILE_CORRUPT
			var backup := FileAccess.get_file_as_string(path+".bak")
			if not _valid(backup): return ERR_FILE_CORRUPT
			var keep := Atomic.preserve(path,backup)
			if keep!=OK: return keep
			previous = ""
	var err := Atomic.store(path, text, previous, observer)
	if err!=OK: push_warning("Profile write failed for %s (%s)" % [path,error_string(err)])
	return err
