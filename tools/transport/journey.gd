extends "res://native/tests/test_aurelia.gd"
## Actual sector slot and Atlas reentry, including a mid-trip F5 save.
const Ticket = preload("res://native/transport/journey.gd")

func _run():
	for route: String in ["exchange","express","ferry","tower"]:
		clear_slot()
		enter()
		demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
			"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
		var zone := 8
		var ticks := 500
		match route:
			"exchange":
				p.position = Chapter.HUB+city.chapter.exchange.ENTRY
				city.chapter.clock = 0.
			"express":
				zone = 9
				ticks = 244
				assert(city.travel(zone))
				p.position = city.line.global_position+Vector3(4.6,.91,32.)
			"ferry":
				zone = 9
				ticks = 122
				assert(city.travel(zone))
				city.canal.visit(city,2)
				var ship = city.canal.port(city)
				p.position = ship.global_position+Vector3(.4,.92,ship.bank*12.)
			"tower":
				zone = 10
				ticks = 147
				assert(city.travel(zone))
				city.night_city.visit(1)
				p.position = city.night_city.tower.global_position+Vector3(-4,.85,0)
		for i in 6: await physics_frame
		tap("USE")
		for i in ticks: await physics_frame
		assert(not p.is_physics_processing() and demo.world.progress[Ticket.KEY].route==route)
		var at: Vector3 = p.global_position
		var elapsed: float = demo.world.progress[Ticket.KEY].t
		var save := InputEventKey.new()
		save.keycode = KEY_F5
		save.pressed = true
		demo._unhandled_key_input(save)
		assert(not demo.world.save_failed)
		enter()
		if zone!=8:
			demo.transit.toggle()
			demo.transit.choose(zone)
		for i in 2: await physics_frame
		assert(not p.is_physics_processing() and not demo.transit.opened)
		assert(absf(demo.world.progress[Ticket.KEY].t-elapsed)<.061)
		assert(p.global_position.distance_to(at)<3.8)
		assert(not city.travel(0))
		for i in 2200:
			await physics_frame
			if p.is_physics_processing(): break
		for i in 7: await physics_frame
		assert(p.is_physics_processing() and p.is_on_floor())
		assert(not demo.world.progress.has(Ticket.KEY))
		print("RESUMED ",route," ",at," at ",elapsed," -> ",p.global_position)
		enter()
		assert(not demo.world.progress.has(Ticket.KEY))
	clear_slot()
	demo.queue_free()
	for i in 12: await process_frame
	print("PASS F5, scene recreation, four Atlas returns, arrival and slot cleanup")
	# Let the real-time audio thread consume queued stops after fixed-step QA.
	var until := Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
