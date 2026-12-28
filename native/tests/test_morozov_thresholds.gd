extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	var player = demo.player
	var hands = player.viewmodel
	hands.play_action("rewind")
	for tick in 24: hands.update_pose(1./60.,Vector3.ZERO,true,false)
	var left: Vector3 = hands.arms[0].position
	var right: Vector3 = hands.arms[1].position
	hands.play_action("interact")
	hands.update_pose(1./60.,Vector3.ZERO,true,false)
	assert(left.distance_to(hands.arms[0].position)<.04)
	assert(right.distance_to(hands.arms[1].position)<.04)
	for id in demo.interiors.door_colliders:
		var door = demo.interiors.door_colliders[id]
		var center: Vector3 = door.global_position
		player.position = center + Vector3(0,-.35,1.25)
		player.velocity = Vector3.ZERO
		player.touch_move = Vector2.ZERO
		for tick in 10: await physics_frame
		player.touch_move = Vector2.UP
		for tick in 18: await physics_frame
		assert(player.position.z-center.z>.45 and player.aimed_id()==id)
		assert(player.interact_aimed())
		for tick in 6: await physics_frame
		player.touch_move = Vector2.ZERO
		var start: Vector3 = player.position
		assert(absf(start.z-center.z)<.2)
		demo.structure.rewind_all()
		for tick in 14: await physics_frame
		assert(not demo.world.states[id].active and door.position.x>1.)
		assert(absf(player.position.z-start.z)<.01)
		player.touch_move = Vector2.UP
		for tick in 18: await physics_frame
		assert(player.position.z < center.z-1. and door.position==Vector3.ZERO)
	print("PASS: interrupted hand motion, four closed doors, sector rewind underfoot and delayed closure")
	quit()
