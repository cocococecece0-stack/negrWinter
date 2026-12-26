extends "res://native/tests/test_aurelia.gd"

func route_cycle(count: int, area: int):
	var traffic := Flow.new(count)
	traffic.enable_visits()
	var route := traffic.visit
	route.district = area
	route.threshold = -6.3-area
	var id := Flow.Visit.SLOT
	var crossings := 0
	var inspected := false
	var previous_z := route.point(0.).y
	var high := Vector3(0,40,0)
	for tick in 3900:
		var before := traffic.state[id]
		var prev := route.point(before.x)
		var open := route.needs_door(before.x)
		route.aperture = move_toward(route.aperture,1. if open else 0.,.05)
		traffic.advance(1./60.,tick/60.,high,area%2==1,false)
		var now := traffic.positions[id]
		assert(now.distance_to(prev)<.033)
		if (now.y>=route.threshold)!=(previous_z>=route.threshold):
			assert(absf(now.x)<.9 and route.aperture>.98)
			crossings += 1
		if traffic.state[id].w>0. and now.y>0.:
			assert(traffic.state[id].y==0.)
			inspected = true
		previous_z = now.y
		if crossings==2 and now.x>14.: break
	assert(inspected and crossings==2)
	var saved := traffic.state[id]
	var facing := traffic.turns[id]
	for tick in 240: traffic.advance(1./60.,0.,high,false,false)
	for tick in 240: traffic.advance(1./60.,0.,high,false,true)
	assert(traffic.state[id]==saved and traffic.turns[id]==facing)
	traffic.state[id] = Vector4(2.45,1.5,3.,0.)
	route.aperture = 0.
	for tick in 260: traffic.advance(1./60.,0.,high,false,false)
	assert(traffic.positions[id].y<route.threshold-1. and traffic.state[id].y==0.)
	route.aperture = 1.
	var block := Vector3(-.78,1.,route.threshold+.6)
	for tick in 260: traffic.advance(1./60.,0.,block,false,false)
	assert(traffic.positions[id].y<block.z-.85 and traffic.state[id].y==0.)

func _run():
	for i in 4: route_cycle(12 if i%2 else 24,i)
	print("PASS: visitor route, player priority, glass clearance, dwell and rewind")
	clear_slot()
	enter()
	var chapter = city.chapter
	for i in 4:
		chapter.visit(i)
		var room = chapter.nearby_venue()
		var id := Flow.Visit.SLOT
		chapter.flow.state[id] = Vector4(2.+(room.front+16.8-2.)/12.,0.,0.,0.)
		for tick in 30: await physics_frame
		assert(room.aperture>.99 and room.visitor_near)
		var visitor = chapter.actors[id]
		assert(visitor.visible)
		var local: Vector3 = room.to_local(visitor.global_position)
		assert(absf(local.x+.78)<.03 and local.z<room.front)
		for tick in 150: await physics_frame
		assert(room.to_local(visitor.global_position).z>room.front)
		chapter.flow.state[id] = Vector4(5.,0.,0.,3.)
		for tick in 32: await physics_frame
		assert(not room.visitor_near and room.aperture==0.)
	chapter.visit(0)
	p.position = Chapter.HUB+Vector3(0,1,30)
	chapter.flow.state[0] = Vector4(30,0,0,0)
	chapter.lighting(true)
	chapter._update_life(0.)
	assert(chapter.contact[0].collision_layer==1)
	assert(chapter.beams[0].visible)
	# A cast through the side of the stopped coupe must hit its actual hull.
	# Freeze simulated motion for one sync, keeping the player on the centreline.
	chapter.set_physics_process(false)
	await physics_frame
	await physics_frame
	var hit = p.move_and_collide(Vector3(3.1,0.,0.),true)
	assert(hit and hit.get_collider()==chapter.contact[0])
	chapter.set_physics_process(true)
	var n := 0
	for beam in chapter.beams.values():
		if beam.visible: n += 1
	assert(n<=chapter.beam_limit)
	chapter.lighting(false)
	chapter.set_rain(false)
	chapter._update_life(0.)
	for beam in chapter.beams.values(): assert(not beam.visible)
	chapter.ending = "rewind"
	chapter.pulse = 1.
	chapter._update_life(0.)
	for hull in chapter.contact.values(): assert(hull.collision_layer==0)
	assert(city.travel(0))
	clear_slot()
	print("PASS: four venue sensors, pooled visitor, traffic colliders and headlights")
	quit()
