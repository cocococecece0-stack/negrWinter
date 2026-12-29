extends SceneTree
## Exercise the live generators at game scale without a capture or save events.
const Walker = preload("res://native/aurelia_walker.gd")
const Residents = preload("res://native/living/residents.gd")
func _initialize(): call_deferred("_run")

func inventory(city: Node):
	var ids := {}
	for sk in city.find_children("*","Skeleton3D",true,false):
		var person = sk.get_parent()
		if person is Walker: ids[person.person_id] = true
	var sorted := ids.keys()
	sorted.sort()
	return sorted

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.player.set_physics_process(false)
	var city = demo.districts
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3},true)
	var old_events: int = demo.world.events.size()
	var all := {}
	var residents: Residents
	for node in city.get_children():
		if node is Residents: residents=node
	for zone in [0,2,0,8,9,10,0]:
		assert(city.travel(zone))
		for k in 4: await physics_frame
		var ids: Array = inventory(city)
		print("Zone ",zone," active identities ",ids)
		for id in ids: all[id]=true
		if zone<8:
			assert(residents.get_child_count()==2)
			var resident: Walker = residents.get_child(0)
			assert(resident.person_id==zone)
			demo.get_node("Weather").set_weather(2)
			await physics_frame
			assert(resident.acting.exposure>.95)
		if zone==8:
			var ch = city.chapter
			ch.set_physics_process(false)
			var actor: Walker = ch.walkers[11]
			var saved := Vector3(actor.cycle,actor.clock,actor.acting.elapsed)
			var at: Vector4 = ch.flow.state[11]
			for j in 90:
				ch._update_life(1./60.)
				actor._apply(1./60.)
			ch.ending="rewind"
			ch.pulse=2.
			for j in 90: ch._update_life(1./60.)
			var now := Vector3(actor.cycle,actor.clock,actor.acting.elapsed)
			print("Rewind ",saved.distance_to(now))
			assert(ch.flow.state[11]==at and saved.distance_to(now)<.0001)
			ch.pulse=0.
			ch.set_rain(true,false)
			ch.lighting(true,false)
			ch._update_life(1./60.)
			assert(actor.acting.exposure==1. and actor.acting.late and not actor.acting.hold)
		if zone==9:
			var port = city.canal.port(city)
			city.line.sky.select(3)
			port.strides[0]=20.4
			for k in 6: port._patrol(1./60.,Vector3(9,1,-1))
			assert(port.quay.pause[0]>.25 and port.walkers[0].acting.exposure==1.)
			for k in 210: port._patrol(1./60.,Vector3(9,1,-1))
			assert(port.strides[0]>20.5)
			var rider: Walker = city.line.passenger
			for sit in [0.,.2,.5,.8,1.,.8,.5,0.]:
				rider.sit_fraction = sit
				rider._lod("mobile")
				rider._apply(.05)
				var foot := rider.rig.get_bone_global_pose(rider.joints[5]).origin
				assert(absf(foot.y-.108)<.015)
			assert(rider.acting.rising==true)
		if zone==10:
			var street=city.night_city.streets
			var first: Walker = street.actors[0]
			var home := first.position
			for frame in 42: street.pedestrian.move(street,1./60.,home+Vector3(.4,1,.3))
			assert(first.speaking and first.position==home)
			var far := Vector3(0,1,42)
			for frame in 1140: street.pedestrian.move(street,1./60.,far)
			print("Court metres ",street.steps)
			for metres in street.steps: assert(metres>5.)
	assert(demo.world.events.size()==old_events)
	print("Distinct residents ",all.size())
	assert(all.size()==16)
	print("PASS streaming, weather, pier wait, seat, speech, court paths, event budget")
	quit()
