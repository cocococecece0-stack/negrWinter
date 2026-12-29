extends "res://tools/interior_world/state.gd"
## Run first from the clean PR92 checkout with --write-v2 and then V3.
## Always set XDG_DATA_HOME to the same disposable directory for both.
func _run():
	assert(OS.has_environment("INTERIOR_TEST_SLOT"))
	slot=OS.get_environment("INTERIOR_TEST_SLOT")
	assert(slot.begins_with("qa_v2_") and slot.is_valid_filename())
	start()
	var world=demo.world
	var path=world._save_path()
	if "--write-v2" in OS.get_cmdline_user_args():
		assert(not FileAccess.file_exists(path))
		world.create_checkpoint()
		assert(demo.interiors.interact(door))
		await enter_flat()
		for i in 4: await act(i)
		assert(world.events.size()==5 and world.save_world())
		print("V2_WRITTEN")
	else:
		assert(world.load_world())
		await enter_flat()
		var f=stream.active
		assert(f.target==[true,true,true,true] and f.inspected)
		assert(world.events.size()==5 and not world.states.has(f.stock.id))
		assert(f.activate(5,false))
		await ticks(36)
		assert(f.stock.amount==1. and world.events.size()==6)
		world.rewind_sector()
		await ticks(36)
		assert(not f.target.has(true) and f.stock.amount==0. and world.events.is_empty())
		print("V2_TO_V3_PASS drawer lamp exhibit case + storage, sector rewind")
	demo.free()
	quit()
