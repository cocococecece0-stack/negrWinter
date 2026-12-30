extends "res://native/tests/test_aurelia.gd"
## Actual touch button and the same per-frame route controllers used by play.
func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	assert(city.journey.departures()[0].period==30.)
	assert(city.travel(9))
	var rows: Array=city.journey.departures()
	assert(rows[0].stops.size()==3 and rows.size()==7)
	p.position=city.line.to_global(Vector3(4.6,.91,32.))
	await ride("express",city.line,173)
	for i in 4:
		city.canal.visit(city,i)
		var ship=city.canal.port(city)
		assert(ship.index==i and city.journey.departures()[i+1].resident)
		p.position=ship.to_global(Vector3(.35,.92,ship.bank*12.))
		await ride("ferry",ship,124)
	var yard=city.line.yards[1]
	p.position=yard.to_global(Vector3(24.,.91,0))
	city.stream(p.position)
	for tick in 5: await physics_frame
	tap("USE")
	assert(yard.running)
	for tick in 92: await physics_frame
	var before: float=yard.clock
	tap("REWIND")
	for tick in 30:
		await physics_frame
		assert(yard.terminal.bundle.position.y+.1065>=yard.terminal.lift_frame.position.y+.073)
	assert(yard.clock<before-.42)
	assert(city.travel(10))
	city.night_city.visit(1)
	assert(city.journey.departures()[0].stops.size()==2)
	p.position=city.night_city.tower.to_global(Vector3(-4,.85,0))
	await ride("tower",city.night_city.tower,175)
	assert(city.travel(1))
	p.position=city.bus.curb(1)
	for i in 5: await physics_frame
	touch.overlay.open("ATLAS")
	touch.overlay.choose("TRAVEL")
	assert(demo.transit.opened)
	demo.transit.choose(2)
	for i in 2000:
		await physics_frame
		if city.bus.riding: break
	assert(city.bus.riding)
	await ride("relay_bus",city.bus,205)
	assert(city.district==2)
	clear_slot()
	print("PASS live departures, two touch rewinds on seven journeys, both gates, HX-07 reverse and landings")
	demo.queue_free()
	# Allow the mixer to consume queued stops after fixed-step runs.
	var end:=Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<end:
		OS.delay_msec(4)
		await process_frame
	quit()

func ride(route: String,vehicle,delay: int):
	if route!="relay_bus":
		for i in 5: await physics_frame
		tap("USE")
	for tick in delay: await physics_frame
	assert(city.journey.ticket.route==route and not p.is_physics_processing())
	for step in 2:
		var before: float=vehicle.elapsed
		tap("REWIND")
		for i in 19: await physics_frame
		assert(vehicle.elapsed<before-.26 and vehicle.elapsed>=0.)
		assert(p.position.is_finite() and not city.travel(8))
		assert(not city.journey.departures().is_empty())
	for tick in 1100:
		await physics_frame
		if p.is_physics_processing(): break
	for i in 8: await physics_frame
	assert(p.is_on_floor() and p.is_physics_processing() and city.journey.ticket.is_empty())
	print("LAND ",route," ",p.position)
