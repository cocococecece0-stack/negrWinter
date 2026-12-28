extends SceneTree
## Run: godot --headless --path . --script res://native/tests/test_world_state.gd
const WorldState = preload("res://native/world_state.gd")

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var state = WorldState.new()
	state.save_slot = "automated_test"
	state.sector_id = "isolated"
	root.add_child(state)
	var node := Node3D.new()
	root.add_child(node)
	state.register_object("test/wall", node)
	assert(node.visible)
	assert(state.damage("test/wall", 100.0))
	assert(not node.visible)
	assert(state.save_world())
	var second = WorldState.new()
	second.save_slot = "automated_test"
	second.sector_id = "isolated"
	root.add_child(second)
	var restored := Node3D.new()
	root.add_child(restored)
	second.register_object("test/wall", restored)
	assert(second.load_world())
	assert(not restored.visible)
	assert(second.rewind_object("test/wall"))
	assert(restored.visible)
	assert(second.damage("test/wall", 100.0))
	second.rewind_sector()
	assert(restored.visible)
	second.create_checkpoint()
	assert(second.damage("test/wall", 100.0))
	assert(not restored.visible)
	second.restore_checkpoint()
	assert(restored.visible)
	var door := Node3D.new()
	root.add_child(door)
	second.register_object("test/door", door, 1.0)
	var open_state: Dictionary = second.states["test/door"].duplicate(true)
	open_state["active"] = true
	assert(second.set_object_state("test/door", open_state))
	assert(second.states["test/door"]["active"])
	assert(second.rewind_object("test/door"))
	assert(not second.states["test/door"].has("active"))
	assert(second.set_object_state("test/door", open_state))
	assert(second.save_world())
	var third = WorldState.new()
	third.save_slot = "automated_test"
	third.sector_id = "isolated"
	root.add_child(third)
	var new_door := Node3D.new()
	root.add_child(new_door)
	third.register_object("test/door", new_door, 1.0)
	assert(third.load_world())
	assert(third.states["test/door"]["active"])
	var save_path: String = second._save_path()
	assert(DirAccess.copy_absolute(save_path, save_path + ".bak") == OK)
	var corrupt := FileAccess.open(save_path, FileAccess.WRITE)
	assert(corrupt != null)
	corrupt.store_string("{broken-json")
	corrupt.close()
	var fourth = WorldState.new()
	fourth.save_slot = "automated_test"
	fourth.sector_id = "isolated"
	root.add_child(fourth)
	var recovered_door := Node3D.new()
	root.add_child(recovered_door)
	fourth.register_object("test/door", recovered_door, 1.0)
	assert(fourth.load_world())
	assert(fourth.states["test/door"]["active"])
	var backup := FileAccess.get_file_as_string(save_path + ".bak")
	assert(fourth.save_world())
	assert(FileAccess.get_file_as_string(save_path + ".bak") == backup)
	# An older slot lacks a section now registered before load_world().
	var added := Node3D.new()
	root.add_child(added)
	fourth.register_object("test/added", added, 45.)
	assert(fourth.load_world())
	fourth.restore_checkpoint()
	assert(fourth.states["test/added"].health == 45.)
	# The file parses, but cannot be applied or rewound. Prefer the valid backup.
	var valid = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	for key in ["states", "baseline", "events"]:
		var broken = valid.duplicate(true)
		if key == "events":
			broken.events = [{"object_id":"test/door","before":null}]
		else:
			broken[key]["test/door"] = null
		var stream := FileAccess.open(save_path, FileAccess.WRITE)
		stream.store_string(JSON.stringify(broken))
		stream.close()
		assert(fourth.load_world() and fourth.recovered_backup)
		assert(fourth.states["test/door"] is Dictionary)
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(save_path + ".bak")
	print("PASS: persistence, local rewind, sector rewind, checkpoint, interactive state and backup recovery")
	quit(0)

