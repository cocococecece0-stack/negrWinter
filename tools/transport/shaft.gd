extends "res://native/tests/test_aurelia.gd"

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	assert(city.travel(10))
	city.night_city.visit(1)
	var tower = city.night_city.tower
	for hz in [30,60]:
		Engine.physics_ticks_per_second = hz
		for floor_id in [0,1]:
			p.global_position = tower.global_position+Vector3(-4.,floor_id*32.+.82,.71)
			for i in 5: await physics_frame
			tap("USE")
			assert(tower.riding)
			var last: Vector3 = p.global_position
			var passed := 0
			for tick in 7*hz:
				await physics_frame
				var height: float = tower.lift.position.y
				var at: Vector3 = tower.to_local(p.global_position)
				for i in 4:
					var gate = tower.gates.leaves[i]
					assert(gate.has_node("Grille"))
					if height>.001 and height<31.999: assert(absf(gate.position.z)<.461)
					if absf(at.x+2.)<.37 and absf(at.y-gate.position.y)<2.:
						assert(absf(gate.position.z)>1.34 and absf(at.z)<.05)
						passed += 1
				assert(last.distance_to(p.global_position)<.42)
				last = p.global_position
				if not tower.riding: break
			assert(passed>=6 and not tower.riding and p.is_physics_processing())
			for i in 6: await physics_frame
			assert(p.is_on_floor())
	print("PASS tower up and down, closed shaft in motion, clear doors at 30/60 Hz")
	demo.queue_free()
	for i in 6: await process_frame
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
