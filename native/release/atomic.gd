extends RefCounted
## All candidates reside beside the destination, including on iOS.
## Flush, close and read back before either rename. Keep the old backup if
## the primary is corrupt. A reader never consumes a partially written file.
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

static func rotate(path: String, previous: String) -> Error:
	var err := stage(path + ".bak.tmp", previous)
	if err != OK: return err
	return DirAccess.rename_absolute(path + ".bak.tmp", path + ".bak")

static func store(path: String, text: String, previous: String) -> Error:
	var err := stage(path + ".tmp", text)
	if err != OK: return err
	if not previous.is_empty():
		err = rotate(path, previous)
		if err != OK: return err
	return DirAccess.rename_absolute(path + ".tmp", path)
