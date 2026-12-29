extends "res://native/tests/test_aurelia.gd"
const Line = preload("res://native/transport/exchange.gd")

func _run():
	clear_slot()
	enter()
	var chapter = city.chapter
	var rail = chapter.exchange
	var traveller = rail.commute.rider
	var train = chapter.train
	var coach = rail.interior.get_parent()
	# Exercise the production controller in both directions without changing
	# the chapter clock's physics rate or running the walking controller.
	for hz in [30,60]:
		for direction in [1,-1]:
			var old := Vector3.INF
			var crossing := 0
			for i in range(60*hz+1):
				chapter.clock = float(direction*i)/hz
				rail.update(chapter,1./hz)
				var local: Vector3 = traveller.position
				var here: Vector3 = traveller.global_position
				if old.is_finite(): assert(old.distance_to(here)<1.08)
				if absf(local.x+1.96)<.3:
					assert(absf(local.z)<.38 and absf(rail.doors[0].position.z)>1.35)
					assert(is_equal_approx(train.position.z,14.))
					crossing += 1
				if is_equal_approx(local.x,-3.54): assert(absf(here.z-24.15)<.05)
				if traveller.seated: assert(local.distance_to(rail.commute.seat)<.001)
				old = here
			assert(crossing>3)
	print("PASS platform, seat and return in both timeline directions at 30 and 60 Hz")
	demo.queue_free()
	for i in 8: await process_frame
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
