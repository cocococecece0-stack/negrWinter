extends SceneTree
## Move the actual sprinting capsule against bays and through each central portal.
func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	assert(city.travel(10))
	demo.get_node("MissionHUD").explore()
	var player = demo.player
	player.set_physics_process(true)
	player.touch_sprint = true
	var failures := 0
	for court in 3:
		city.night_city.visit(court)
		var origin: Vector3 = city.night_city.HUB + Vector3.RIGHT*100.*court
		for x in [-11.84,-8.84,-5.84,-4.36,-3.13,0.,3.13,4.36,5.84,8.84,11.84]:
			player.position = origin + Vector3(x,.82,76.)
			player.rotation = Vector3.ZERO
			player.velocity = Vector3.ZERO
			player.touch_move = Vector2.DOWN
			for tick in 50: await physics_frame
			var eye: Vector3 = player.camera.global_position-origin
			# z=79.51 window, 78.83 column and 78.82 buttress cap.
			var limit := 79.1 if absf(x)==4.36 else 78.7
			if (eye.z < 82. if x==0. else eye.z > limit) or not player.is_on_floor():
				print("Blocked passage or penetration ",court," ",x," eye ",eye)
				failures += 1
		for side in [-1,1]:
			for z in [84.58,89.,93.42]:
				player.position = origin + Vector3(side*15.,.82,z)
				player.velocity = Vector3.ZERO
				player.touch_move = Vector2(-side,0)
				for tick in 32: await physics_frame
				if absf(player.camera.global_position.x-origin.x)<12.95:
					print("Side buttress ",court," ",player.camera.global_position-origin)
					failures += 1
	print("Market sweep failures ", failures)
	if failures==0: print("PASS: three portals and 48 solid approaches")
	quit(int(failures!=0))
