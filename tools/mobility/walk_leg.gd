extends "res://native/tests/test_aurelia.gd"
## One initial placement per origin, then only walk controls, USE and Atlas.
## The opposite platform is reached by the carrier, including on the F5 run.
var delays := 0
var completed := 0
var restored := 0
var path_metres := 0.

func walk_to(dest: Vector3):
	var start: Vector3 = p.global_position
	for i in 360:
		var v: Vector3 = dest-p.global_position
		v.y = 0.
		if v.length()<.13: break
		var dir: Vector3 = p.global_basis.inverse()*v.normalized()
		p.touch_move = Vector2(dir.x,dir.z)
		await physics_frame
	p.touch_move = Vector2.ZERO
	for i in 8: await physics_frame
	var delta: Vector3 = dest-p.global_position
	delta.y = 0.
	print("WALK ",start," to ",p.global_position," remain ",delta.length())
	assert(delta.length()<.55 and p.is_physics_processing() and p.is_on_floor())
	path_metres += start.distance_to(p.global_position)

func ticket_reload(route: String):
	var zone: int = city.district
	var old: Vector3 = p.camera.global_position
	var elapsed: float = city.journey.ticket.t
	var key := InputEventKey.new()
	key.keycode = KEY_F5
	key.pressed = true
	demo._unhandled_key_input(key)
	assert(not demo.world.save_failed)
	enter()
	if zone!=8:
		demo.transit.toggle()
		demo.transit.choose(zone)
	for i in 2: await physics_frame
	assert(not p.is_physics_processing() and city.journey.ticket.route==route)
	assert(absf(city.journey.ticket.t-elapsed)<.061)
	assert(p.camera.global_position.distance_to(old)<3.8)
	assert(not city.travel(0))
	print("RESTORED ",route," t=",elapsed," eye ",p.camera.global_position)
	restored+=1

func board(route: String, dest: int, reboot: bool):
	if route=="relay_bus":
		assert(city.bus.nearby())
		demo.transit.toggle()
		demo.transit.choose(dest)
		assert(city.bus.waiting)
		for i in 4400:
			await physics_frame
			if city.bus.riding: break
	else: tap("USE")
	for i in 3: await physics_frame
	assert(not p.is_physics_processing() and city.journey.ticket.route==route)
	var block: StaticBody3D
	var inside := false
	var distance := 0.
	var previous: Vector3 = p.camera.global_position
	for i in 4200:
		await physics_frame
		if p.is_physics_processing(): break
		var trip = city.journey
		var t: float = trip.ticket.t
		if route=="exchange": t-=trip.ticket.arrival
		var threshold: float = {"exchange":8.7,"express":4.,"ferry":2.1,"tower":2.65,"relay_bus":4.}[route]
		var at: Vector3 = p.camera.global_position
		var step := at.distance_to(previous)
		# A district exchange streams a new world origin behind the bus curtain.
		if step>50.:
			assert(route=="relay_bus" and absf(t-city.bus.HALF)<.04)
		else:
			assert(step<2.2)
			distance += step
		previous = at
		if route!="exchange" and "--obstacles" in OS.get_cmdline_user_args():
			if not block and t>trip._docking()-.45:
				block = StaticBody3D.new()
				var collision := CollisionShape3D.new()
				collision.shape = BoxShape3D.new()
				collision.shape.size = Vector3(.43,1.41,.47)
				block.add_child(collision)
				demo.add_child(block)
				block.global_position = trip.landing()
			if trip.exit_blocked and is_instance_valid(block) and block.is_inside_tree():
				var before: float = trip.ticket.t
				for tick in 12: await physics_frame
				assert(absf(before-trip.ticket.t)<.0001 and not p.is_physics_processing())
				demo.remove_child(block)
				delays += 1
				print("HOLD ",route," ",before," ",block.position)
		if t<threshold or inside: continue
		inside = true
		var carrier: Node3D = trip.cabin.get_parent()
		var local := carrier.to_local(at)
		print("RIDER ",route," ",at," local ",local," direction ",-p.camera.global_basis.z)
		assert(absf(local.x)<1.55 and absf(local.z)<2. and local.y<2.5)
		assert(trip.cabin.is_visible_in_tree() and not p.viewmodel.visible)
		if reboot:
			await ticket_reload(route)
			previous = p.camera.global_position
	for i in 10: await physics_frame
	if block: block.free()
	assert(inside and distance>5. and p.is_physics_processing() and p.is_on_floor())
	assert(p.viewmodel.visible and not demo.world.progress.has(city.journey.KEY) and city.journey.cabin==null)
	print("ARRIVAL ",route," ",p.global_position," camera m ",distance)
	completed+=1

func pair(route: String, start: Vector3, finish: Vector3, approach: Vector3, back: Vector3, reboot: bool):
	p.global_position = start+approach
	for i in 15: await physics_frame
	if route=="relay_bus": assert(not city.bus.nearby())
	elif route=="express": assert(city.line._near(city.line.to_local(p.position))<0)
	elif route=="ferry": assert(city.canal.port(city).nearby(p)<0)
	await walk_to(start)
	await board(route,2,false)
	assert(p.position.distance_to(finish)<.65)
	await walk_to(finish+back)
	await walk_to(finish)
	await board(route,1,reboot)
	assert(p.position.distance_to(start)<.65)
	await walk_to(start+approach)

func _run():
	root.disable_3d = "--view-rides" not in OS.get_cmdline_user_args()
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var again := "--resume" in OS.get_cmdline_user_args()
	var step := Vector3.BACK*3.7
	if "--all-stops" in OS.get_cmdline_user_args():
		var exchange: Vector3 = Chapter.HUB+city.chapter.exchange.ENTRY
		await pair("exchange",exchange,exchange,step,step,again)
	assert(city.travel(9))
	await pair("express",city.line.to_global(Vector3(4.6,.91,32)),city.line.to_global(Vector3(4.6,.91,-300)),step,step,again)
	city.canal.visit(city,2)
	var ship = city.canal.port(city)
	var quay: Vector3 = ship.global_position+Vector3.UP*.92
	var lip: Vector3 = Vector3.BACK*12.*ship.from_side
	await pair("ferry",quay+lip,quay-lip,lip.normalized()*4.,-lip.normalized()*4.,again)
	if "--all-stops" in OS.get_cmdline_user_args():
		assert(city.travel(10))
		city.night_city.visit(1)
		var tower: Vector3 = city.night_city.tower.to_global(Vector3(-4.,.85,0.))
		await pair("tower",tower,tower+Vector3.UP*32.,Vector3.LEFT*3.,Vector3.LEFT*3.,again)
	assert(city.travel(1))
	await pair("relay_bus",city.bus.curb(1),city.bus.curb(2),step,step,again)
	assert(completed>=6 and (not again or restored*2==completed))
	if "--obstacles" in OS.get_cmdline_user_args(): assert(delays==completed-(2 if completed==10 else 0))
	print("PASS ",completed," legs ",restored," resumed, walked ",path_metres," m")
	clear_slot()
	demo.queue_free()
	for i in 12: await process_frame
	OS.delay_msec(170)
	quit()
