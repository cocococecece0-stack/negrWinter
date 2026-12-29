extends "res://native/tests/test_aurelia.gd"
## Sample the real moving rigid hull twice, including both door sweeps.
const Line = preload("res://native/transport/exchange.gd")

func _run():
	clear_slot()
	enter()
	var chapter = city.chapter
	var rail = chapter.exchange
	var coach = rail.interior.get_parent()
	var body = coach.get_node("PassengerShell")
	assert(body.get_child_count()==7 and rail.doors.size()==2)
	for door in rail.doors: assert(door.has_node("Leaf"))
	for label in ["CommuterA","CommuterB"]:
		var rider = coach.get_node(label)
		assert(rider.seated and absf(rider.position.y+.454*rider.scale.y+.887)<.001)
		assert(absf(rider.position.z)>1.34)
	assert(rail.interior.mesh.get_surface_count()==1)
	assert(rail.interior.mesh.get_aabb().size.y>=3.)
	p.position = Chapter.HUB+Line.ENTRY
	for i in 8: await physics_frame
	var hits := 0
	for hz in [30,60]:
		Engine.physics_ticks_per_second = hz
		chapter.clock = 0.
		tap("USE")
		assert(chapter.direction==Line.RIDING)
		var crossed := 0
		for i in 37*hz:
			await physics_frame
			if chapter.direction==0: break
			var at: Vector3 = coach.to_local(p.global_position)
			var eye: Vector3 = coach.to_local(p.camera.global_position)
			if absf(at.x+1.96)<.37 and absf(at.z)<2.:
				assert(absf(rail.doors[0].position.z)>1.35)
				assert(absf(at.z)<.06 and eye.y<.88 and at.y> -1.)
				crossed += 1
			if absf(chapter.train.position.z-14.)>.01 and chapter.clock>6.:
				assert(absf(rail.doors[0].position.z+.45)<.001)
				assert(absf(at.x)<.01 and absf(at.z)<.01 and absf(at.y+.49)<.01)
				assert(eye.y>-.4 and eye.y<.85)
				hits += 1
		assert(crossed>=6 and chapter.direction==0 and p.is_physics_processing())
		for i in 6: await physics_frame
		assert(p.is_on_floor())
		print("GATE ",hz,"Hz, clear samples ",crossed)
	print("PASS closed moving carriage ",hits," rider frames with deck, glazing and door clearance")
	demo.free()
	for i in 3: await process_frame
	quit()
