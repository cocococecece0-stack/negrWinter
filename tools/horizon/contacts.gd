extends "res://native/tests/test_prop_contacts.gd"
## A real stream swap, with NO idle or physics frame between the garden,
## shipyard and return. Preserve the original impulse and rollback oracles.
func _run():
	root.disable_3d = true
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	pool = demo.get_node("Climate/PropResponse")
	assert(city.travel(9))
	var ticks := Engine.get_process_frames()
	var registered := [-1,-1]
	for i in 4:
		for j in 2:
			var where := Vector3(11980,1,-300 if j==0 else 300)
			demo.player.position = where
			city.stream(where)
			var target := _seek("Pendant" if j==0 else "Spanner")
			assert(target and _hit(target))
			assert(not _seek("Spanner" if j==0 else "Pendant"))
			if i==0: registered[j] = pool.registered_count()
			assert(registered[j]==pool.registered_count())
			demo.world.rewind_sector()
			assert(pool.active_count()==0 and target.last_pose==target.rest)
	assert(Engine.get_process_frames()==ticks)
	demo.free()
	for i in 3: await process_frame
	print("PASS synchronous garden/yard x4, same frame contacts, registry stable ",registered)
	quit()
