extends "res://native/tests/test_xinhai_shipyard.gd"
func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(9))
	await _visit(300.)
	var yard = city.line.yards[1]
	var bay = yard.terminal
	p.position = yard.to_global(Vector3(24.,.91,0))
	for tick in 5: await physics_frame
	tap("USE")
	assert(yard.running and bay.bundle.has_node("BundleVolume"))
	var lifted := false
	var settled := false
	for tick in 370:
		await physics_frame
		var cargo: float = bay.bundle.position.y
		var forks: float = bay.lift_frame.position.y
		assert(cargo>=-.031 and cargo<=.87)
		assert(cargo+.1065>=forks+.074-.0001)
		if cargo>.84: lifted = true
		if lifted and cargo<-.029: settled = true
	assert(lifted and settled)
	tap("USE")
	assert(not yard.running)
	var old: float = bay.bundle.position.y
	for i in 15: await physics_frame
	assert(bay.bundle.position.y==old)
	var previous: WeakRef = weakref(bay.bundle)
	await _visit(-300.)
	assert(not previous.get_ref() and not bay.bundle)
	await _visit(300.)
	assert(bay.bundle and bay.bundle.position.y==old)
	print("PASS HX 07 switch, pallet lift, contact, set down, pause and stream return")
	demo.queue_free()
	for i in 5: await process_frame
	quit()
