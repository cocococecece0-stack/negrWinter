extends "res://native/tests/test_aurelia.gd"

func _run():
	clear_slot()
	enter()
	var key: String=city.journey.KEY
	var stops:=0
	for i in [1,3,6,5,4,7,2,0]:
		var dest: int=(i+1)%8
		assert(city.travel(i))
		var bus=city.bus
		p.position=bus.curb(i)
		for j in 6: await physics_frame
		assert(bus.nearby())
		demo.transit.toggle()
		demo.transit.choose(dest)
		assert(bus.waiting and not demo.transit.opened)
		demo.transit.toggle()
		demo.transit.choose(dest)
		assert(not bus.waiting)
		demo.transit.toggle()
		demo.transit.choose(dest)
		bus.fleet.set_physics_process(false)
		var hz:=30 if i%2 else 60
		for j in hz*68:
			bus.fleet._physics_process(1./hz)
			if bus.riding: break
		assert(bus.riding and not p.is_physics_processing())
		assert(not city.travel(9))
		bus.fleet.set_physics_process(true)
		bus.set_physics_process(false)
		var door_seen:=false
		var seated:=false
		var restarted:=false
		for j in hz*14:
			if not bus.riding: break
			bus._physics_process(1./hz)
			city.journey._physics_process(0.)
			if bus.aperture>.99: door_seen=true
			if bus.elapsed>bus.LOCK and bus.elapsed<bus.TOTAL-bus.LOCK:
				assert(bus.aperture<.001)
				assert(p.position.distance_to(bus.fleet.coach.to_global(Vector3(-.71,1.397,.34)))<.002)
				seated=true
			if i in [1,3] and not restarted and bus.elapsed>(4. if i==1 else 8.):
				restarted=true
				var at: Vector3=p.position
				var zone: int=city.district
				var save:=InputEventKey.new()
				save.keycode=KEY_F5
				save.pressed=true
				demo._unhandled_key_input(save)
				assert(not demo.world.save_failed)
				enter()
				demo.transit.toggle()
				demo.transit.choose(zone)
				for tick in 2: await physics_frame
				bus=city.bus
				assert(bus.riding and p.position.distance_to(at)<.35)
				bus.set_physics_process(false)
		assert(door_seen and seated and not bus.riding and p.is_physics_processing())
		assert(city.district==dest and not demo.world.progress.has(key))
		for tick in 10: await physics_frame
		print("BUS ",i," to ",dest," landing ",p.position," floor ",p.is_on_floor()," ",hz,"Hz")
		assert(p.is_on_floor() and bus.nearby() and p.position.distance_to(bus.curb(dest))<.55)
		stops+=1
	assert(stops==8)
	clear_slot()
	print("PASS eight bus stops, cancellation, door interlocks, seated travel, F5 on both sides of transfer, on-foot return")
	demo.queue_free()
	# Allow the mixer to consume queued stops after fixed-step runs.
	var end:=Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<end:
		OS.delay_msec(4)
		await process_frame
	quit()
