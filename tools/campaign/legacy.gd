extends "res://tools/campaign/journey.gd"
## --write-fixture runs against the *original* world_state.gd in a scratch
## project. The reader uses the same isolated XDG directory with the current checkout.
const POWER := "morozov/north/demo/power/main"

func _run():
	if flags.has("--pr102"):
		root.disable_3d=true
		await enter()
		assert(save.id()=="free" and save.ending()=="chorus" and not save.locked)
		var log: Array=save.data.log.duplicate(true)
		assert(not save.data.has("schema") and not log.is_empty())
		await travel(0)
		await meet(0)
		await say("visit")
		await reopen()
		assert(save.data.schema==1 and save.data.log.size()==log.size())
		assert(save.ending()=="chorus" and save.harmony())
		for i in log.size(): assert(log[i].line==save.data.log[i].line)
		print("PASS PR102 original journal, afterword, resave and chorus")
		game.queue_free()
		await frames(8)
		quit()
		return
	var tag := "PR92" if flags.has("--pr92") else "PR99"
	if flags.has("--write-fixture"):
		var w = load("res://native/world_state.gd").new()
		var board := Node3D.new()
		root.add_child(w)
		root.add_child(board)
		assert(not FileAccess.file_exists(w._save_path()))
		w.register_object(POWER,board,1.)
		w.states[POWER].active = true
		w.progress = {"stage":1,"legacy_proof":tag,"relays":5,"memo":[12,"older"]}
		if tag=="PR99":
			w.progress.merge({"completed":true,"stage":3,"relays":255,
				"aurelia_stage":3,"aurelia_ending":"rewind","xinhai_grid":7,"xinhai_canal":3},true)
		w.create_checkpoint()
		assert(w.set_object_state(POWER,{"health":1.,"destroyed":false,"active":false}))
		assert(w.save_world())
		print("WROTE ",tag)
		quit()
		return
	root.disable_3d = true
	await enter()
	if game.mission.completed: await travel(0)
	var world = game.world
	assert(world.progress.legacy_proof==tag and save.data.is_empty() and world.events.size()==1)
	assert(not world.states[POWER].active)
	await act("LOG")
	await button("TICKET")
	await button("START")
	await button("CH1")
	await button("KEEP")
	assert(not paused and save.id()=="breach")
	assert(world.events.size()==1 and world.events[0].object_id==POWER)
	world.rewind_sector()
	assert(world.states[POWER].active and save.pick("spool")==1)
	await reopen()
	world = game.world
	assert(world.progress.memo[1]=="older" and world.progress.legacy_proof==tag)
	assert(save.id()=="breach" and world.events.is_empty())
	assert(c.signals==(5 if tag=="PR92" else 255))
	if tag=="PR99":
		assert(game.mission.completed and c.noctis_open() and world.progress.aurelia_ending=="rewind")
	world.restore_checkpoint()
	assert(save.pick("spool")==1)
	print("PASS ",tag," preserved objectives, named foreign keys, relay mask, physical history, checkpoint and chosen answer")
	game.queue_free()
	await frames(6)
	quit()
