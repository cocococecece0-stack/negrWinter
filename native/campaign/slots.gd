extends RefCounted
## Select a different expedition save, never delete or truncate another one.
const FILE := "user://expedition_slot.cfg"
const KEYS := ["slot_01","ticket_02","ticket_03"]
static func current() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(FILE)==OK:
		var key = cfg.get_value("campaign","slot")
		if key in KEYS: return key
	return KEYS[0]

static func switch(scene, index: int):
	if index<0 or index>=KEYS.size() or scene.leaving or scene.world.transient: return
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
