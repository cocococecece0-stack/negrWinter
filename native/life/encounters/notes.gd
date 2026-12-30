extends RefCounted
## Evidence travels with the slot. Props use WorldState's reversible suffix.
## A decision is separate from both, even when restoring an older checkpoint.
const MEMORY := "encounter_witness_v1"
const PREFIX := "field_notes/encounter/v1/"
const DECISION := "encounters/v1/"
var journal
var world

func attach(owner):
	journal = owner.climate.journal
	world = owner.scene.world
	journal.bind_scenario(MEMORY, snapshot, restore)
	world.history_step.connect(_legacy)

# PR105 checkpoints can contain other scenarios but predate this adapter.
# Their baseline has no encounter knowledge. Do not carry future clues back.
func _legacy(action: StringName, record: Dictionary):
	if action!=&"restore": return
	var snap = record.get(journal.SNAP)
	if snap is Dictionary and snap.get("scenarios") is Dictionary and snap.scenarios.get(MEMORY) is Dictionary: return
	world.progress.erase(MEMORY)

func snapshot() -> Dictionary:
	var data = world.progress.get(MEMORY)
	return data.duplicate(true) if data is Dictionary else {}

func restore(value: Dictionary):
	if value.is_empty(): world.progress.erase(MEMORY)
	else: world.progress[MEMORY] = value

func result(id: String) -> String:
	var choices = world.progress.get(journal.ANCHORS)
	if choices is Dictionary and choices.get(DECISION+id) is String:
		return choices[DECISION+id]
	return ""

# JSON numbers deserialize as floats. Array.has uses typed equality.
func _index(value, limit: int) -> bool:
	return typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(value) and value>=0 and value<=limit and value==int(value)

func evidence(id: String) -> int:
	var data = world.progress.get(MEMORY)
	if data is Dictionary:
		var record = data.get(id)
		if record is Dictionary and _index(record.get("bits"),3):
			return int(record.bits)
	return 0

func read(id: String) -> Dictionary:
	var value = world.states.get(PREFIX+id)
	if value is Dictionary and value.get("v")==1 and _index(value.get("step"),4):
		if typeof(value.get("at")) in [TYPE_INT,TYPE_FLOAT] and is_finite(value.at):
			return value
	return {"step":0,"at":0.}

func can_undo(id: String) -> bool:
	if not result(id).is_empty(): return false
	for i in range(world.events.size()-1,-1,-1):
		var event: Dictionary = world.events[i]
		if event.object_id==PREFIX+id: return journal.includes(event)
	return false

# Only the head, the trimmed baseline entries and this object's state can
# change. Keep shallow references until the atomic slot rename succeeds.
func change(id: String, step: int, seen: int, undo := false) -> bool:
	if world.batch_depth or not result(id).is_empty(): return false
	var key := PREFIX+id
	var old = world.states.get(key)
	var previous = world.progress.get(MEMORY)
	var history: Array[Dictionary] = world.events.duplicate()
	var origin: Dictionary = world.baseline.duplicate()
	var serial: int = world.next_event_id
	var now: float = journal.climate.clock.seconds
	if seen:
		var updated := snapshot()
		updated[id] = {"bits":seen|evidence(id),"at":now}
		world.progress[MEMORY] = updated
	var ok := true
	world.begin_batch()
	if undo:
		ok = world.rewind_object(key)
	elif step>=0:
		if not world.states.has(key):
			world.states[key] = {"v":1,"step":0,"at":0.}
			world.baseline[key] = world.states[key].duplicate()
		ok = world.set_object_state(key,{"v":1,"step":step,"at":now})
	if not ok:
		if previous==null: world.progress.erase(MEMORY)
		else: world.progress[MEMORY] = previous
	world.end_batch()
	if ok and (world.transient or not world.save_failed): return true
	world.next_event_id = serial
	world.events = history
	world.baseline = origin
	if old==null: world.states.erase(key)
	else: world.states[key] = old
	if previous==null: world.progress.erase(MEMORY)
	else: world.progress[MEMORY] = previous
	return false
