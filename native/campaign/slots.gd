extends RefCounted
## Select a different expedition save, never delete or truncate another one.
const FILE := "user://expedition_slot.cfg"
const KEYS := ["slot_01","ticket_02","ticket_03"]
# Run before the first registration / mission autosave. A rejected profile
# is never replaced with an empty expedition, even by an unrelated autosave.
static func protect(world):
	if world.transient: return
	var path: String = world._save_path()
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak") and not FileAccess.file_exists(path+".tmp"): return
	var payload: Dictionary = world._read_valid_save(path)
	for ext in [".bak",".tmp"]:
		var candidate:Dictionary=world._read_valid_save(path+ext)
		if payload.is_empty(): payload=candidate
	var progress: Dictionary = payload.get("progress",{})
	const M = preload("memory.gd")
	if world.incompatible_slot or payload.is_empty() or (progress.has(M.KEY) and not M.valid(progress[M.KEY])):
		world.set_meta("ticket_read_only",true)
		world.transient = true

static func current() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(FILE)==OK:
		var key = cfg.get_value("campaign","slot")
		if key in KEYS: return key
	return KEYS[0]

static func switch(scene, index: int):
	if index<0 or index>=KEYS.size() or scene.leaving or (scene.world.transient and not scene.world.has_meta("ticket_read_only")): return
	if not scene.world.save_world(): return
	var cfg := ConfigFile.new()
	cfg.set_value("campaign","slot",KEYS[index])
	if cfg.save(FILE)!=OK: return
	scene.leaving = true
	var status: Error = scene.get_tree().change_scene_to_file("res://native/morozov_destructible_demo.tscn")
	if status!=OK:
		scene.leaving = false
		cfg.set_value("campaign","slot",scene.save_slot)
		cfg.save(FILE)
		push_error(error_string(status))
