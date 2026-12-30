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

static func replace(path: String, text: String) -> Error:
	var err := stage(path + ".tmp",text)
	if err != OK: return err
	return DirAccess.rename_absolute(path + ".tmp",path)

static func preserve(path: String, previous: String) -> Error:
	# v1 has no separate migration bit. Freeze the first validated predecessor
	# once, including when it was recovered from a backup.
	if FileAccess.file_exists(path+".original"): return OK
	return replace(path+".original",previous)

static func rotate(path: String, previous: String) -> Error:
	var err := preserve(path,previous)
	if err != OK: return err
	return replace(path+".bak",previous)

static func store(path: String, text: String, previous: String, observer := Callable()) -> Error:
	var err := stage(path + ".tmp", text)
	if err != OK: return err
	if observer.is_valid(): observer.call("stage")
	if not previous.is_empty():
		err = rotate(path, previous)
		if err != OK: return err
		if observer.is_valid(): observer.call("rotate")
	err = DirAccess.rename_absolute(path + ".tmp", path)
	if err==OK and observer.is_valid(): observer.call("commit")
	return err
