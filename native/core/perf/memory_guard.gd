extends Node
## Only owns optional cache references. No queue_free on nodes, saves or actors.
signal pressure_changed(level: int)
signal scale_changed(scale: float, reason: String)
const Profile = preload("budget.gd")
const IDLE_MS := 10000
const MAX_ENTRIES := 64
const RELEASE_BATCH := 4
class Entry:
	var item: RefCounted
	var bytes: int
	var seen: int
	var active := false
	var pins := 0
	var readers := 0
	func idle() -> bool: return not active and pins == 0 and readers == 0

var profile := Profile.new()
var mobile := OS.get_name()=="iOS"
var records := {}
var bytes := 0
var pressure := 0
var recover_at := 0
var next_sweep := 0
var elapsed := 0.0
var frames := 0
var relieved := 0
var warnings := 0
var _last_present := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	profile.changed_by_user.connect(_update_sampling)
	_update_sampling()

func _update_sampling():
	elapsed = 0.
	frames = 0
	_last_present = 0
	set_process(not records.is_empty() or pressure > 0 or (mobile and profile.adaptive))

func can_prefetch() -> bool:
	return pressure == 0 and bytes < limit() and records.size() < MAX_ENTRIES

func limit() -> int:
	return profile.CACHE_MIB[profile.tier] * 1048576

func store(key: StringName, value: RefCounted, estimate: int, active := false, now := Time.get_ticks_msec()) -> bool:
	if not value or estimate < 1 or records.has(key) or records.size() >= MAX_ENTRIES: return false
	if not active and (pressure or estimate > limit()): return false
	if not active and bytes + estimate > limit():
		sweep(now, estimate)
		if bytes + estimate > limit(): return false
	var row := Entry.new()
	row.item = value
	row.bytes = estimate
	row.active = active
	row.seen = now
	records[key] = row
	bytes += estimate
	set_process(true)
	return true

func acquire(key: StringName, pin := false) -> RefCounted:
	var row: Entry = records.get(key)
	if not row: return null
	if pin: row.pins += 1
	else: row.readers += 1
	return row.item

func release(key: StringName, pin := false, now := Time.get_ticks_msec()) -> bool:
	var row: Entry = records.get(key)
	if not row or (row.pins if pin else row.readers) <= 0: return false
	if pin: row.pins -= 1
	else: row.readers -= 1
	row.seen = now
	return true

func activate(key: StringName, active: bool, now := Time.get_ticks_msec()) -> bool:
	var row: Entry = records.get(key)
	if not row: return false
	row.active = active
	row.seen = now
	return true

func sweep(now: int, reserve := 0) -> int:
	var retired := 0
	while retired < RELEASE_BATCH:
		var candidate: Entry
		var victim: StringName
		for key: StringName in records:
			var row: Entry = records[key]
			if not row.idle(): continue
			if not candidate or row.seen < candidate.seen:
				candidate = row
				victim = key
		if not candidate: break
		if pressure == 0 and bytes + reserve <= limit() and now - candidate.seen < IDLE_MS: break
		bytes -= candidate.bytes
		records.erase(victim)
		relieved += 1
		retired += 1
	return retired

func _notification(what):
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		warn_memory(Time.get_ticks_msec())
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_last_present = 0

func warn_memory(now: int):
	if not mobile: return
	warnings += 1
	pressure = mini(2, pressure+1)
	recover_at = now+15000
	sweep(now)
	pressure_changed.emit(pressure)
	next_sweep = now
	set_process(true)

func maintain(now: int):
	if pressure > 0 and now >= recover_at:
		pressure -= 1
		recover_at = now + 15000
		pressure_changed.emit(pressure)
	if now >= next_sweep:
		next_sweep = now + (100 if sweep(now)==RELEASE_BATCH else 500)

func _process(_dt):
	var now := Time.get_ticks_msec()
	maintain(now)
	if not mobile or not profile.adaptive:
		if not pressure and records.is_empty(): set_process(false)
		return
	var stamp := Time.get_ticks_usec()
	var delta := stamp - _last_present
	_last_present = stamp
	if delta <= 0 or delta > 150000 or get_tree().paused:
		elapsed = 0.
		frames = 0
		return
	elapsed += delta * .001
	frames += 1
	if elapsed < 250.: return
	var vp := get_viewport()
	var next := profile.recommend(vp.scaling_3d_scale, elapsed / frames, true)
	frames = 0
	elapsed = 0.
	if not is_equal_approx(next, vp.scaling_3d_scale):
		vp.scaling_3d_scale = next
		scale_changed.emit(next,profile.reason)
