extends "res://native/tests/test_aurelia.gd"
const Line = preload("res://native/transport/exchange.gd")

func _run():
	clear_slot()
	enter()
	var chapter = city.chapter
	p.position = Chapter.HUB+Line.ENTRY
	await physics_frame
	await physics_frame
	for i in 6: await physics_frame
	assert(p.is_on_floor() and city.status().contains("Монорельс"))
	tap("USE")
	assert(chapter.direction==Line.RIDING and not city.travel(0))
	demo.transit.toggle()
	assert(not demo.transit.opened)
	var last: Vector3 = p.position
	var extent := 0.
	for tick in 2200:
		await physics_frame
		assert(last.distance_to(p.position)<.59)
		last = p.position
		extent = maxf(extent,absf(last.z-26.))
		if absf(chapter.train.position.z-14.)>.001:
			assert(absf(chapter.exchange.doors[0].position.z+.45)<.0001)
			assert(absf(p.position.z-chapter.train.position.z-12.)<.01)
		if chapter.direction==0: break
	assert(extent>210. and chapter.direction==0)
	for k in 4: await physics_frame
	assert(p.is_on_floor() and p.is_physics_processing())
	chapter.clock = 12.
	tap("USE")
	for k in 123: await physics_frame
	tap("USE")
	for k in 100: await physics_frame
	assert(chapter.direction==0 and p.is_on_floor())
	for i in 3601:
		var t := i/60.
		assert(Line.route(t)>=-215. and Line.route(t)<=177.)
		assert(is_equal_approx(Line.route(t),Line.route(t-60.)))
	print("PASS Exchange boarding, 23 spans, locked motion, return, cancellation, negative clock")
	demo.queue_free()
	for k in 3: await process_frame
	quit()
