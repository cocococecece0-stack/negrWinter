extends "res://tools/interior_world/state.gd"
## Use a disposable real save, with no migration or persistent test objects.
func _stand(s):
	var at: Vector3=s.front.to_global(s.handle)+s.front.global_basis.z*1.42
	p.position=Vector3(at.x,.935,at.z)
	p.velocity=Vector3.ZERO
	await ticks(5)
	p.camera.look_at(s.front.to_global(s.handle))
	assert(stream.active.aim(p)==5)

func _run():
	var hz:=30 if "--30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=hz
	slot="authentic_"+str(Time.get_ticks_usec())
	start()
	var world=demo.world
	var path=world._save_path()
	assert(path.contains(slot))
	world.create_checkpoint()
	assert(world.load_world())
	assert(demo.interiors.interact(door))
	await enter_flat()
	var s=stream.active.stock
	var id: String=s.id
	assert(not world.states.has(id) and not world.objects.has(id))
	await _stand(s)
	tap("USE")
	await ticks(roundi(.24*hz))
	assert(s.amount>.25 and s.amount<.6)
	p.camera.look_at(s.front.to_global(s.handle))
	tap("REWIND")
	await ticks(hz)
	assert(not s.opened and s.amount==0.)
	await _stand(s)
	tap("USE")
	var elapsed:=0
	while s.amount<1. and elapsed<hz:
		elapsed+=1
		await physics_frame
	assert(absf(float(elapsed)/hz-.54)<2.1/hz)
	assert(s.amount==1. and world.events.size()==2)
	var pos: Vector3=s.front.global_position
	for n in 3:
		var old: WeakRef=weakref(s)
		p.position=Vector3(0,1,17)
		await ticks(6)
		assert(stream.active==null and not old.get_ref() and not world.objects.has(id))
		await enter_flat()
		s=stream.active.stock
		assert(s.front.global_position.distance_to(pos)<.001 and s.opened)
	assert(world.save_world())
	demo.free()
	await ticks(3)
	start()
	world=demo.world
	assert(world.load_world())
	await enter_flat()
	s=stream.active.stock
	assert(s.opened and s.amount==1. and world.events.size()==2)
	await _stand(s)
	tap("REWIND")
	await ticks(hz)
	assert(s.amount==0. and world.events.size()==1)
	await _stand(s)
	tap("USE")
	await ticks(hz)
	world.rewind_sector()
	await ticks(hz)
	assert(s.amount==0. and world.events.is_empty())
	# A physical obstruction stops the drawer short without pushing the player.
	var blocked: Vector3=s.front.to_global(s.handle)+s.front.global_basis.z*.454
	p.position=Vector3(blocked.x,.926,blocked.z)
	await ticks(6)
	var parked: Vector3=p.position
	assert(s.use(false))
	await ticks(hz)
	assert(s.amount<.55 and parked.distance_to(p.position)<.025)
	await _stand(s)
	await ticks(hz)
	assert(s.amount==1.)
	world.restore_checkpoint()
	await ticks(hz)
	assert(s.amount==0. and world.events.is_empty())
	demo.free()
	for suffix in ["",".bak",".tmp"]: DirAccess.remove_absolute(path+suffix)
	print("STORAGE_STATE_PASS ",hz," Hz motion frames=",elapsed," obstruction, reverse, 3 remounts, fresh save/load, sector, local and checkpoint")
	quit()
