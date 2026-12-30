extends "res://native/tests/test_aurelia.gd"
## Physical arrival and reverse departure. No repositioning between the
## two legs, apart from advancing the monorail to the next timed departure.
var count := 0

func inspect(route: String, steps: int, carrier: Node3D):
	if route!="relay_bus": tap("USE")
	for i in steps: await physics_frame
	var trip = city.journey
	assert(trip.ticket.route==route and not p.is_physics_processing())
	var unit: MeshInstance3D = trip.cabin
	assert(unit and unit.mesh and unit.get_parent()==carrier and unit.is_visible_in_tree())
	assert(unit.get_child(0) is OmniLight3D and not unit.get_child(0).shadow_enabled)
	assert(not p.viewmodel.visible)
	var panel = trip.repeater
	assert(panel and panel.housing.get_parent()==unit and panel.indicator.mesh!=null)
	var cursor: Transform3D = panel.indicator.transform
	var moved := false
	var sign: Label3D = panel.platform_display
	if route in ["exchange","express"]: assert(sign and not sign.visible)
	if route=="ferry": assert(p.camera.global_basis.z.z*trip.ticket.b>.97)
	var point := carrier.to_local(p.camera.global_position)
	assert(absf(point.x)<1.5 and absf(point.z)<2. and point.y<2.5)
	print("IN ",route," ",p.camera.global_position," local ",point," view ",-p.camera.global_basis.z)
	for i in 2600:
		await physics_frame
		if p.is_physics_processing(): break
		if not panel.indicator.transform.is_equal_approx(cursor): moved = true
	for i in 12: await physics_frame
	assert(moved and trip.repeater==null)
	if sign: assert(sign.visible)
	assert(not is_instance_valid(unit) and trip.ticket.is_empty() and trip.cabin==null)
	assert(p.is_on_floor() and p.is_physics_processing())
	assert(p.viewmodel.visible and not demo.world.progress.has(trip.KEY))
	print("OUT ",route," ",p.position)
	count+=1

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	p.position = Chapter.HUB+city.chapter.exchange.ENTRY
	for i in 7: await physics_frame
	for start in [0.,30.]:
		city.chapter.clock = start
		await inspect("exchange",521,city.chapter.exchange.interior.get_parent())
	assert(city.travel(9))
	for turn in [4.6,11.4]:
		p.position = city.line.to_global(Vector3(turn,.91,32.))
		for i in 7: await physics_frame
		for i in 2: await inspect("express",280,city.line.car)
		assert(city.line.station==1)
	for port in 4:
		city.canal.visit(city,port)
		var ship = city.canal.port(city)
		p.position = ship.to_global(Vector3(.34,.92,ship.bank*12.))
		for i in 7: await physics_frame
		for i in 2: await inspect("ferry",140,ship.boat)
	assert(city.travel(10))
	city.night_city.visit(1)
	var tower = city.night_city.tower
	p.position = tower.to_global(Vector3(-4,.85,0))
	for i in 7: await physics_frame
	for i in 2: await inspect("tower",170,tower.lift)
	assert(city.travel(1))
	p.position = city.bus.curb(1)
	for i in 7: await physics_frame
	for destination in [2,1]:
		demo.transit.toggle()
		demo.transit.choose(destination)
		for i in 4200:
			await physics_frame
			if city.bus.riding: break
		assert(city.bus.riding)
		await inspect("relay_bus",210,city.bus.fleet.coach)
		assert(city.district==destination)
	assert(count==18)
	clear_slot()
	demo.queue_free()
	for i in 12: await process_frame
	OS.delay_msec(160)
	print("PASS 18 boarded legs, cabin attachment, camera, unload, feet and walking control")
	quit()
