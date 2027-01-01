extends RefCounted
## Sibling files only. Callers validate both payloads before store().
## A flush plus same-volume rename protects against process interruption,
## not loss of power before filesystem metadata reaches storage.
static func stage(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(text)
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK: return err
	if FileAccess.get_file_as_string(path) != text: return ERR_FILE_CORRUPT
	return OK

static func replace(path: String, text: String, observer := Callable()) -> Error:
	var err := stage(path + ".tmp",text)
	if err != OK: return err
	if observer.is_valid(): observer.call("original_stage" if path.ends_with(".original") else "backup_stage")
	return DirAccess.rename_absolute(path + ".tmp",path)

static func preserve(path: String, previous: String, observer := Callable()) -> Error:
	# v1 has no separate migration bit. Freeze the first validated predecessor
	# once, including when it was recovered from a backup.
	if FileAccess.file_exists(path+".original"): return OK
	var err := replace(path+".original",previous,observer)
	if err==OK and observer.is_valid(): observer.call("original")
	return err

static func rotate(path: String, previous: String, observer := Callable()) -> Error:
	var err := preserve(path,previous,observer)
	if err != OK: return err
	return replace(path+".bak",previous,observer)

static func store(path: String, text: String, previous: String, observer := Callable()) -> Error:
	var err := stage(path + ".tmp", text)
	if err != OK: return err
	if observer.is_valid(): observer.call("stage")
	if not previous.is_empty():
		err = rotate(path, previous, observer)
		if err != OK: return err
		if observer.is_valid(): observer.call("rotate")
	err = DirAccess.rename_absolute(path + ".tmp", path)
	if err==OK and observer.is_valid(): observer.call("commit")
	return err

# Only after the caller has rejected both predecessors and validated the temp.
# Retain one forensic copy of the damaged primary, including non-text bytes.
static func promote_verified(path:String)->Error:
	if FileAccess.file_exists(path) and not FileAccess.file_exists(path+".damaged"):
		var copy:=path+".damaged.tmp"
		var result:=DirAccess.copy_absolute(path,copy)
		if result!=OK: return result
		var digest:=FileAccess.get_sha256(path)
		if digest.is_empty() or FileAccess.get_sha256(copy)!=digest: return ERR_FILE_CORRUPT
		result=DirAccess.rename_absolute(copy,path+".damaged")
		if result!=OK: return result
	return DirAccess.rename_absolute(path+".tmp",path)
