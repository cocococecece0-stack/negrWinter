extends SceneTree
## Inject only a failed final write. Exercise the production WorldState,
## including trim rollover and a failed undo, without touching a real slot.
class FullDisk extends "res://native/world_state.gd":
	var full := true
	func _write_world() -> bool: return not full

func _initialize():
	var world := FullDisk.new()
	root.add_child(world)
	var journal := preload("res://native/life/journal.gd").new()
	journal.world = world
	journal.climate = {"clock":{"seconds":121.}}
	var notes := preload("res://native/life/encounters/notes.gd").new()
	notes.world = world
	notes.journal = journal
	world.history_limit = 1
	assert(not notes.change("02",1,1))
	assert(world.events.is_empty() and world.states.is_empty() and world.baseline.is_empty())
	assert(world.progress.is_empty() and world.next_event_id==1)
	assert(not journal.commit_decision(notes.DECISION+"02","truth") and world.progress.is_empty())
	world.full = false
	assert(notes.change("02",1,1))
	assert(journal.commit_decision("prior","old"))
	world.full = true
	assert(not journal.commit_decision(notes.DECISION+"02","share"))
	assert(world.progress.decisions_v1=={"prior":"old"})
	assert(not notes.change("03",1,2))
	assert(world.events.size()==1 and world.events[0].id==1 and world.next_event_id==2)
	assert(world.baseline[notes.PREFIX+"02"].step==0)
	assert(not notes.change("02",-1,2,true))
	assert(notes.evidence("02")==1 and notes.read("02").step==1 and world.events.size()==1)
	world.full = false
	assert(notes.change("02",-1,2,true))
	assert(notes.evidence("02")==3 and notes.read("02").step==0 and world.events.is_empty())
	assert(journal.commit_decision(notes.DECISION+"02","truth"))
	assert(not notes.change("02",1,1))
	print("PASS encounter write refusal, decision, eviction, failed undo, retry and seal")
	quit()
