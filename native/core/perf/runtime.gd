extends "memory_guard.gd"
## Scene-local hints. No global state and no route or content authority.
const HINTS := [
	"res://assets/streets/concrete_slab_wall_02_diff_1k.jpg",
	"res://assets/streets/concrete_slab_wall_02_nor_gl_1k.jpg",
	"res://assets/streets/concrete_slab_wall_02_arm_1k.jpg"
]
const BANKS:={"MOROZOV":"north","AURELIA":"bay","XINHAI":"canal","NOCTIS":"gorge"}
var neighbor:=""
var stable_ticks:=0
var warmup := false
var in_flight := ""
var issued := 0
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

# Only the route owner can supply the next region and mounted capability.
# Two quarter-second observations debounce rapidly changing destinations.
func hint_region(region:String, night:bool, available:bool) -> bool:
	var wanted:=""
	if available and BANKS.has(region) and can_prefetch():
		wanted="res://assets/audio/cinematics_v2/"+BANKS[region]+("_night.ogg" if night else "_day.ogg")
	if neighbor==wanted: return not wanted.is_empty()
	neighbor=wanted
	stable_ticks=0
	if watcher.is_stopped() and not wanted.is_empty(): watcher.start()
	return not wanted.is_empty()

func _sample():
	var scene:=get_tree().current_scene
	var live:=not suspended and scene==get_parent() and not scene.is_queued_for_deletion()
	var hinted:bool=live and warmup and scene.scene_file_path=="res://native/main.tscn" and scene.ready_to_play and scene.ui.menu=="map"
	if not hinted: issued=0
	if not can_prefetch(): neighbor=""
	if not in_flight.is_empty():
		var status:=ResourceLoader.load_threaded_get_status(in_flight)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var item:=ResourceLoader.load_threaded_get(in_flight)
			var media:=in_flight==neighbor
			if item and live and (media or (in_flight in HINTS and hinted)) and can_prefetch():
				store(in_flight,item,262144 if media else 5592406)
			if media: neighbor=""
		in_flight=""
		return
	if not live: return
	var path:=""
	if neighbor!="":
		stable_ticks+=1
		if stable_ticks<2: return
		path=neighbor
	elif hinted and issued<HINTS.size():
		path=HINTS[issued]
		issued+=1
	else:
		if not warmup: watcher.stop()
		return
	if not ResourceLoader.has_cached(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path)==OK:
		in_flight=path
	elif path==neighbor: neighbor=""

func _exit_tree():
	if not in_flight.is_empty():
		preload("../boot/drain.gd").finish(get_tree(),in_flight)
		in_flight=""
