extends RefCounted
## PR119. The Session service owns expedition and saved-world selection.
const Profile = preload("res://native/release/profile.gd")
const WORLD := "res://native/main.tscn"
const DISTRICTS := "res://native/morozov_destructible_demo.tscn"
# All of these are used unconditionally in main._ready / city._ready.
const REQUIRED := [
	"res://assets/animations/courier_motion.tres",
	"res://assets/human_v3/actions.tres",
	"res://assets/people_v4/gestures.tres",
	"res://assets/venice_sunset.hdr",
	"res://assets/detail/white_sandstone_bricks_diff_2k.jpg",
	"res://assets/detail/white_sandstone_bricks_nor_gl_2k.jpg",
	"res://assets/detail/white_sandstone_bricks_arm_2k.jpg",
	"res://assets/detail/cobblestone_floor_03_diff_2k.jpg",
	"res://assets/detail/cobblestone_floor_03_nor_gl_2k.jpg",
	"res://assets/detail/cobblestone_floor_03_arm_2k.jpg",
	"res://assets/scans/fire_hydrant.glb",
	"res://assets/scans/painted_wooden_bench.glb",
	"res://assets/scans/metal_trash_can.glb",
	"res://assets/scans/coast_rocks_03.glb",
	"res://assets/scans/concrete_road_barrier.glb", WORLD
]

# No rename, migration, recovery or writes here. DiskProfile.read is the sole
# owner of recovery in main. Check all siblings including future writers.
static func inspect(path := Profile.RUN) -> Dictionary:
	var found := false
	var selected := ""
	var revision := PackedStringArray()
	for suffix in ["", ".bak", ".tmp"]:
		var p: String = path + suffix
		if not FileAccess.file_exists(p): continue
		found = true
		var file := FileAccess.open(p, FileAccess.READ)
		if not file or file.get_length() > 1024*1024: return {"error":ERR_FILE_CANT_READ}
		var text := file.get_as_text()
		if Profile._future(text): return {"error":ERR_FILE_UNRECOGNIZED}
		revision.append(suffix + text.sha256_text())
		if selected.is_empty() and Profile._valid(text):
			selected = p
	if found and selected.is_empty(): return {"error":ERR_FILE_CORRUPT}
	if selected == path+".tmp" and FileAccess.file_exists(path):
		# Automatic tmp promotion would replace the unreadable primary.
		return {"error":ERR_FILE_CORRUPT}
	return {"error":OK,"revision":"|".join(revision),"source":selected.get_extension() if found else "new"}

# Read-only routing, including PR119's selected slot and passenger/road precedence.
# Never use the first slot as a fallback for a damaged index.
static func active_header() -> Dictionary:
	var session = load("res://native/interface/session.gd")
	var cfg:=ConfigFile.new()
	var id:=0
	if FileAccess.file_exists(session.INDEX):
		if cfg.load(session.INDEX)!=OK: return {"error":ERR_FILE_CORRUPT}
		var value=cfg.get_value("world","slot",0)
		if not value is int or value<0 or value>=session.MAX_SLOTS: return {"error":ERR_FILE_CORRUPT}
		id=value
	return slot_header(id)

static func slot_header(id:int) -> Dictionary:
	var session=load("res://native/interface/session.gd")
	if id<0 or id>=session.MAX_SLOTS: return {"error":ERR_INVALID_PARAMETER}
	var result:=inspect(session.path(id))
	if result.error!=OK: return result
	if result.source=="tmp": return {"error":ERR_FILE_CORRUPT}
	var disk=load("res://native/world_state.gd").new()
	disk.save_slot=session.slot(id)
	var path:String=disk._save_path()
	for ext in [".bak",".tmp"]:
		disk._read_valid_save(path+ext)
	var future:bool=disk.incompatible_slot
	disk.free()
	if future: return {"error":ERR_FILE_UNRECOGNIZED}
	if FileAccess.file_exists(path+".tmp") and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"): return {"error":ERR_FILE_CORRUPT}
	var slot:Dictionary=session.inspect(id)
	if slot.state=="incompatible": return {"error":ERR_FILE_UNRECOGNIZED}
	if slot.state=="broken": return {"error":ERR_FILE_CORRUPT}
	if slot.world and not slot.sector.is_empty():
		var save:=JSON.new()
		if save.parse(FileAccess.get_file_as_string(slot.sector))!=OK: return {"error":ERR_FILE_CORRUPT}
		var progress=save.data.get("progress",{})
		if progress is Dictionary: result.outside=progress.has("open_road_v1") and not progress.has("passenger_v4")
	result.merge({"slot":id,"state":slot.state,"world":slot.world,"region":slot.region,"time":slot.time})
	return result
