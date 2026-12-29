extends SceneTree
## No image capture. Visit the campaign scene with the normal travel and tile APIs.
const Residents = preload("res://native/living/residents.gd")
const Walker = preload("res://native/aurelia_walker.gd")
var demo
var city
var residents: Residents
var failures := 0
func _initialize(): call_deferred("_run")

func check(ok: bool, what: String):
	if ok: return
	failures+=1
	push_error(what)

func arrive(at: Vector3):
	demo.player.global_position=at
	city.stream(at)
	for frame in 19: await physics_frame

func patron(at: Vector3, slot: int):
	await arrive(at)
	var manager=residents.patrons
	var actor: Walker=manager.actor
	check(is_instance_valid(actor),"missing patron %d"%slot)
	if not is_instance_valid(actor): return
	demo.player.look_at(actor.global_position+Vector3.UP*1.45,Vector3.UP)
	var start: Vector3=actor.global_position
	var spacing := INF
	var hit := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius=.26
	body.height=1.68
	hit.shape=body
	hit.collision_mask=1
	var occupied := 0
	var space := actor.get_world_3d().direct_space_state
	var acts := {}
	for k in 1000:
		manager.update(city,at,1./60.)
		actor._process(1./60.)
		acts[actor.acting.activity.take]=true
		spacing=minf(spacing,actor.global_position.distance_to(at))
		if k%15==0:
			hit.transform.origin=actor.global_position+Vector3.UP*.88
			if not space.intersect_shape(hit,1).is_empty(): occupied+=1
	print("Patron ",slot," ",start," travel ",manager.travel," overlap ",occupied," acts ",acts.keys())
	check(occupied==0 and manager.travel>2.55 and spacing>1.,"prop clearance or stalled patron")
	check(acts.has(&"survey"),"inspection not played")
	var before=actor.global_position
	for k in 100: manager.update(city,before+Vector3(.6,1.,.6),1./60.)
	check(actor.speaking and before==actor.global_position,"conversation drift")
	await arrive(at+Vector3(0,0,53))
	check(not is_instance_valid(actor),"retained patron")

func _run():
	demo=load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.player.set_physics_process(false)
	city=demo.districts
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3},true)
	var events: int=demo.world.events.size()
	for node in city.get_children():
		if node is Residents: residents=node
	var ids := {}
	for zone in 8:
		check(city.travel(zone),"winter travel")
		for frame in 5: await physics_frame
		var stop: Vector3=city.relay(zone)
		var walker: Walker=residents.get_child(int(city.STOPS[zone].x>0.))
		for i in 2: ids[residents.get_child(i).person_id]=true
		check(walker.acting.activity.context==&"shelter" and absf(walker.global_position.z-stop.z)<2.,"shelter")
		var at := walker.global_position
		print("Stop ",zone," at ",at," look ",walker.person_id)
		for frame in 475: residents._physics_process(1./60.)
		check(absf(at.z-walker.global_position.z)>1.,"commuter jam at "+str(zone))
	check(ids.size()==4,"winter outfits")
	check(city.travel(8),"Aurelia")
	for frame in 4: await physics_frame
	var gallery=city.chapter.flow.visit
	print("Gallery ",gallery.origin+gallery.point(gallery.LOOK))
	check(city.travel(9),"Xinhai")
	await patron(Vector3(11980,1,-298.3),3)
	check(city.travel(10),"Noctis")
	for i in 3:
		await patron(Vector3(16000.+100.*i+(13. if i!=1 else -13.),1,78.+i*8.),i)
	var court=city.night_city.streets
	var jobs := {}
	for k in 2400:
		court.pedestrian.move(court,1./60.,Vector3(9,1,53))
		for j in [0,2,4]:
			var worker: Walker=court.actors[j]
			if worker.busy: jobs[j]=worker.position
	print("Guild jobs ",jobs)
	check(jobs.size()==3,"all three indoor work positions")
	check(city.travel(0),"return")
	check(events==demo.world.events.size(),"cosmetic event leak")
	print("Route failures ",failures)
	quit(int(failures>0))
