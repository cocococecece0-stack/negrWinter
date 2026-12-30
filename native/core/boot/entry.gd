extends RefCounted
## PR118's actual entry. The optional district scene is owned by main.enter_morozov.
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
