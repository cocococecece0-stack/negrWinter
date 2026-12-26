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
	var save_path: String = second._save_path()
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(save_path + ".bak")
	print("PASS: persistent destruction, local rewind, sector rewind")
	quit(0)
