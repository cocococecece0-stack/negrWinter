extends Node
## Persistent sector state and reversible event history for Morozov.
## Add this node as a child of a test scene, then call register_object().
signal before_rewind(kind: StringName, ids: Array)
signal after_rewind(kind: StringName, ids: Array)
signal slot_loaded
signal sampling
var in_scope: Callable
var clearance: Callable
signal state_changed(object_id: String, state: Dictionary)

# Synchronous observers may attach optional v1-compatible metadata. Never
# synthesize history events for visual effects or call save from the observer.
signal history_step(action: StringName, record: Dictionary)

const Sector = preload("core/save_v4/sector.gd")
const CausalDisk = Sector.Disk
var save_generation := 0
var _bound_path := ""
var _saving := false
var _loading := false
# Only generations of already validated bytes, never mutable payloads or live ledgers.
var _verified := {}
var _committed_digest := ""
var causal := CausalDisk.Ledger.new()
var causal_enabled:=false
signal timeline_loaded

const Atomic = preload("res://native/release/atomic.gd")
var extra_fields := {}
var incompatible_slot := false
const FORMAT_VERSION := 1
@export var save_slot := "slot_01"
@export var sector_id := "morozov_north_004"
@export var history_limit := 512

var objects: Dictionary = {}
var states: Dictionary = {}
var events: Array[Dictionary] = []
var next_event_id := 1
var baseline: Dictionary = {}
var progress: Dictionary = {}
var transient := false
var recovered_backup := false
var batch_depth := 0
var save_failed := false

func begin_batch() -> void:
	batch_depth += 1

func end_batch() -> void:
	assert(batch_depth > 0)
	batch_depth -= 1
	if batch_depth == 0:
		save_world()

func _save_path() -> String:
	return "user://worlds/%s/%s.json" % [save_slot, sector_id]

func register_object(object_id: String, node: Node3D, max_health: float = 100.0) -> void:
	assert(not object_id.is_empty())
	assert(not objects.has(object_id), "Duplicate persistent object ID")
	objects[object_id] = {"node": node, "max_health": max_health}
	if not states.has(object_id):
		states[object_id] = {"health": max_health, "destroyed": false}
	if not baseline.has(object_id):
		baseline[object_id] = states[object_id].duplicate(true)
	_apply(object_id)

func _apply(object_id: String) -> void:
	if not objects.has(object_id) or not states.has(object_id):
		return
	var node: Node3D = objects[object_id]["node"]
	if not is_instance_valid(node):
		return
	node.visible = not bool(states[object_id].get("destroyed", false))
	node.set_meta("world_health", float(states[object_id].get("health", 100.0)))
	state_changed.emit(object_id, states[object_id].duplicate(true))

func damage(object_id: String, amount: float) -> bool:
	if not states.has(object_id) or amount <= 0.0:
		return false
	var before: Dictionary = states[object_id].duplicate(true)
	var after: Dictionary = before.duplicate(true)
	after["health"] = maxf(0.0, float(before["health"]) - amount)
	after["destroyed"] = after["health"] <= 0.0
	if before == after:
		return false
	_record(object_id, before, after)
	return true

func set_object_state(object_id: String, new_state: Dictionary) -> bool:
	if not states.has(object_id):
		return false
	var before: Dictionary = states[object_id].duplicate(true)
	if before == new_state:
		return false
	_record(object_id, before, new_state.duplicate(true))
	return true

func _history_step(action: StringName, record: Dictionary):
	# The caller already saves when its state change has finished.
	batch_depth += 1
	history_step.emit(action,record)
	batch_depth -= 1

func create_checkpoint() -> void:
	_history_step(&"checkpoint",progress)
	baseline = states.duplicate(true)
	if causal_enabled: causal.mark()
	events.clear()
	save_world()

func restore_checkpoint() -> void:
	if clearance.is_valid() and not clearance.call(baseline): return
	before_rewind.emit(&"restore",states.keys())
	_history_step(&"restore",progress)
	states = baseline.duplicate(true)
	if causal_enabled: causal.macro()
	events.clear()
	for object_id in states:
		_apply(object_id)
	after_rewind.emit(&"restore",states.keys())
	save_world()

func _record(object_id: String, before: Dictionary, after: Dictionary) -> void:
	events.append({"id": next_event_id, "object_id": object_id, "before": before, "after": after})
	_history_step(&"record",events.back())
	next_event_id += 1
	_trim_history()
	states[object_id] = after.duplicate(true)
	_apply(object_id)
	save_world()

func _trim_history():
	var drop := events.size()-history_limit
	if drop<=0: return
	for i in drop:
		var oldest: Dictionary = events[i]
		baseline[oldest.object_id] = oldest.get("after",states.get(oldest.object_id,oldest.before)).duplicate(true)
	if drop==1: events.pop_front()
	else: events = events.slice(drop)

func rewind_object(object_id: String) -> bool:
	for i in range(events.size() - 1, -1, -1):
		var event: Dictionary = events[i]
		if event["object_id"] == object_id:
			if in_scope.is_valid() and not in_scope.call(event): return false
			if clearance.is_valid() and not clearance.call({object_id:event.before}): return false
			before_rewind.emit(&"object",[object_id])
			states[object_id] = event["before"].duplicate(true)
			_history_step(&"object",event)
			if causal_enabled and event.has("causal_event"): causal.restore(event.causal_event)
			events.remove_at(i)
			_apply(object_id)
			after_rewind.emit(&"object",[object_id])
			save_world()
			return true
	return false

func rewind_sector() -> bool:
	# Only a contiguous suffix per object is reversible. Never cross a later
	# update by another sector even when both refer to the same mechanism.
	var blocked := {}
	var delta := {}
	var keep: Array[Dictionary] = []
	var first := {}
	for i in range(events.size()-1,-1,-1):
		var event: Dictionary = events[i]
		var id: String = event.object_id
		if blocked.has(id) or (in_scope.is_valid() and not in_scope.call(event)):
			blocked[id] = true
			keep.append(event)
		else:
			delta[id] = event.before
			first = event
	if clearance.is_valid() and not clearance.call(delta): return false
	before_rewind.emit(&"sector",delta.keys())
	_history_step(&"sector",first)
	if causal_enabled:
		for e in events:
			if e.has("causal_event") and e not in keep: causal.restore(e.causal_event)
	keep.reverse()
	events = keep
	for id in delta: states[id] = delta[id].duplicate(true)
	for id in delta: _apply(id)
	after_rewind.emit(&"sector",delta.keys())
	save_world()
	return true

func save_world(observer:=Callable()) -> bool:
	if _saving or _loading: return false
	if transient or batch_depth > 0:
		return true
	_saving=true
	save_failed = not _write_world(observer)
	_saving=false
	return not save_failed

func _write_world(observer:Callable) -> bool:
	if _bound_path!="" and _bound_path!=_save_path(): return false
	var district = get_parent().get_node_or_null("Districts") if get_parent() else null
	if district and district.get("country"): district.country.snapshot()
	sampling.emit()
	var path := _save_path()
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		push_error("Cannot create world save directory: %s" % err)
		return false
	var payload := {"progress": progress, "version": FORMAT_VERSION, "sector": sector_id, "states": states, "baseline": baseline, "events": events, "next_event_id": next_event_id}
	if incompatible_slot: return false
	payload.merge(extra_fields)
	if causal_enabled:
		payload[CausalDisk.FIELD]=CausalDisk.encode(causal)
	var text := Sector.encode(payload,save_generation+1) if causal_enabled else JSON.stringify(payload)
	if _generation(text)<0: return false
	# A valid primary does not authorise replacing another build's generations.
	for ext in [".bak",".tmp",".bak.tmp",".original.tmp"]:
		if not FileAccess.file_exists(path+ext): continue
		var sibling:=_generation(FileAccess.get_file_as_string(path+ext))
		if ext==".bak" and sibling>save_generation: return false
		if ext==".tmp" and sibling>=0 and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak"): return false
		if incompatible_slot: return false
	var previous := ""
	if FileAccess.file_exists(path):
		previous = FileAccess.get_file_as_string(path)
		var current:=_generation(previous)
		if current>save_generation: return false
		if current>0 and current==save_generation and _committed_digest!="" and previous.sha256_text()!=_committed_digest:
			return false # same generation, different writer or restored branch
		if current<0:
			if incompatible_slot or not FileAccess.file_exists(path+".bak"): return false
			var backup := FileAccess.get_file_as_string(path+".bak")
			var fallback:=_generation(backup)
			if fallback<0 or fallback>save_generation: return false
			if Atomic.preserve(path,backup)!=OK: return false
			previous = ""
	if Atomic.store(path, text, previous,observer)!=OK: return false
	_bound_path=path
	_committed_digest=text.sha256_text()
	if causal_enabled: save_generation+=1
	recovered_backup = false
	return true

func _generation(text:String)->int:
	# Re-read the files on every commit. Coarse filesystem timestamps cannot
	# identify a stale writer, and a different slot may reuse a generation.
	var digest:=text.sha256_text()
	var key:=sector_id+":"+digest
	if _verified.has(key): return _verified[key]
	var parsed:=_decode(text)
	if parsed.is_empty(): return -1
	var n:=int(parsed.get("save_generation",0))
	if _verified.size()>=3: _verified.erase(_verified.keys()[0])
	_verified[key]=n
	return n

func _read_valid_save(path: String, output:=[]) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	return _decode(FileAccess.get_file_as_string(path),output)

func _valid_state(value: Variant) -> bool:
	if not value is Dictionary: return false
	var health = value.get("health",100.)
	return (health is int or health is float) and is_finite(health) and value.get("destroyed",false) is bool

func _decode(text: String, output:=[]) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {}
	var parsed = parser.data
	if not (parsed is Dictionary):
		return {}
	if (parsed.has("version") and parsed.version!=FORMAT_VERSION) or Sector.future(parsed):
		incompatible_slot = true
		return {}
	if not Sector.valid(parsed): return {}
	var decoded:CausalDisk.Ledger
	if parsed.has(CausalDisk.FIELD):
		decoded=CausalDisk.decode(parsed[CausalDisk.FIELD])
		if not decoded: return {}
	if not parsed.has("version") or parsed.get("sector", "") != sector_id:
		return {}
	if not (parsed.get("states", null) is Dictionary) or not (parsed.get("events", null) is Array):
		return {}
	# Validate nested records before committing anything to the live scene.
	# Older v1 slots may omit the baseline, progress and event counter.
	if not parsed.get("progress", {}) is Dictionary or not parsed.get("baseline", {}) is Dictionary:
		return {}
	var counter = parsed.get("next_event_id", 1)
	if not CausalDisk.Ledger.integer(counter,0,CausalDisk.MAX_INT):
		return {}
	for records in [parsed.states, parsed.get("baseline", {})]:
		for state in records.values():
			if not _valid_state(state):
				return {}
	for event in parsed.events:
		if not event is Dictionary or not event.get("object_id") is String or not _valid_state(event.get("before")):
			return {}
		# Rollover must be able to advance the checkpoint (both historical writers supply after).
		if not _valid_state(event.get("after")):
			return {}
	if parsed.get("save_version")==Sector.VERSION and not Sector.linked(parsed.events,decoded,int(counter)): return {}
	output.assign([decoded,text.sha256_text()])
	return parsed

func load_world() -> bool:
	if _saving or _loading or transient:
		return false
	var path := _save_path()
	incompatible_slot = false
	var validated:=[]
	var parsed = _read_valid_save(path,validated)
	recovered_backup = false
	if parsed.is_empty() and not incompatible_slot:
		parsed = _read_valid_save(path + ".bak",validated)
		recovered_backup = not parsed.is_empty()
	if parsed.is_empty() and not incompatible_slot:
		parsed = _read_valid_save(path+".tmp",validated)
		if not parsed.is_empty() and (FileAccess.file_exists(path) or DirAccess.rename_absolute(path+".tmp",path)!=OK):
			save_failed = true
			return false
	if parsed.is_empty(): return false
	_loading=true
	_committed_digest=validated[1]
	if parsed.has(CausalDisk.FIELD):
		causal=validated[0]
		causal_enabled=true
	elif causal_enabled:
		causal=CausalDisk.Ledger.new()
	_bound_path=path
	extra_fields = parsed.duplicate()
	extra_fields.erase(CausalDisk.FIELD)
	save_generation=int(parsed.get("save_generation",0))
	for key in Sector.META+["progress","version","sector","states","baseline","events","next_event_id"]:
		extra_fields.erase(key)
	progress = parsed.get("progress", {})
	states = parsed.states
	baseline = parsed.get("baseline", {})
	# The checkpoint must also contain sections introduced since this save.
	for object_id in objects:
		if not states.has(object_id):
			states[object_id] = {"health": objects[object_id]["max_health"], "destroyed": false}
	for object_id in states:
		if not baseline.has(object_id):
			baseline[object_id] = states[object_id].duplicate(true)
	events.assign(parsed.events)
	next_event_id = maxi(1, int(parsed.get("next_event_id", 1)))
	# Earlier slots sometimes missed the counter or individual IDs.
	var previous := 0
	for event in events:
		var value = event.get("id")
		if not (value is float or value is int) or not is_finite(value) or int(value)<=previous:
			event.id = previous+1
		previous = int(event.id)
	next_event_id = maxi(next_event_id,previous+1)
	_trim_history()
	timeline_loaded.emit()
	for object_id in objects:
		_apply(object_id)
	slot_loaded.emit()
	_loading=false
	return true
