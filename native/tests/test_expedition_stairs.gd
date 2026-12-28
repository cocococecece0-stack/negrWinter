extends SceneTree

func _initialize():
	call_deferred("_run")

func _run():
	var stairs = preload("res://native/morozov_stairwell.gd").new()
	root.add_child(stairs)
	var player = preload("res://native/morozov_player.gd").new()
	root.add_child(player)
	for level in stairs.floors - 1:
		var base: float = level * stairs.floor_height
		var low := base + 1.03
		var mid := base + 2.43
		var high := base + 3.93
		for flight in [[-1.1,2.4,low,mid], [1.1,7.3,mid,high], [-1.1,7.3,mid,low], [1.1,2.4,high,mid]]:
			player.position = Vector3(flight[0],flight[2]+.04,flight[1])
			player.velocity = Vector3.ZERO
			player.touch_move = Vector2.ZERO
			for i in 10: await physics_frame
			var ascent := signf(flight[3]-flight[2])
			player.touch_move = Vector2(0,signf(4.-flight[1]))
			for i in 62:
				var y: float = player.camera.global_position.y
				await physics_frame
				var rise: float = (player.camera.global_position.y-y)*ascent
				# Allow sub-centimetre capsule recovery at the landing seam.
				assert(rise > -.01 and rise < .05)
			assert(absf(player.position.y-flight[3]) < .01 and player.is_on_floor())
	print("PASS: eight flights both ways, continuous camera height and grounded landings")
	quit()
