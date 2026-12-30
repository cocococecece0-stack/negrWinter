extends "memory_guard.gd"
## Optional autoload. Observes the existing map, never initiates travel.
const HINTS := [
	"res://assets/streets/concrete_slab_wall_02_diff_1k.jpg",
	"res://assets/streets/concrete_slab_wall_02_nor_gl_1k.jpg",
	"res://assets/streets/concrete_slab_wall_02_arm_1k.jpg"
]
var warmup := false
var in_flight := ""
var issued := 0
var open := false
var suspended := false
var watcher: Timer

func _ready():
	super()
	mobile = OS.get_name() == "iOS" or (OS.has_feature("editor") and OS.get_cmdline_user_args().has("--touch"))
	warmup = OS.get_cmdline_user_args().has("--boot-warmup")
	watcher = Timer.new()
	watcher.wait_time = 0.25
	add_child(watcher)
	watcher.timeout.connect(_sample)
	if warmup: watcher.start()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED: suspended = true
	if what == NOTIFICATION_APPLICATION_RESUMED: suspended = false

func _sample():
	var scene := get_tree().current_scene
	var hinted: bool = not suspended and warmup and scene and scene.scene_file_path=="res://native/main.tscn" and scene.ready_to_play and scene.ui.menu=="map"
	if not hinted:
		issued = 0
		open = false
	if not in_flight.is_empty():
		var status := ResourceLoader.load_threaded_get_status(in_flight)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var item := ResourceLoader.load_threaded_get(in_flight)
			if item and hinted and open and can_prefetch():
				# Conservative RGBA8 + mips, never assume ASTC residency.
				store(in_flight,item,5592406)
		in_flight = ""
		return
	if not hinted or issued >= HINTS.size() or not can_prefetch(): return
	open = true
	var path: String = HINTS[issued]
	issued += 1
	if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path): return
	if ResourceLoader.load_threaded_request(path)==OK: in_flight = path
