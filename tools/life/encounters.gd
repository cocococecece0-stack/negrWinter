extends "res://tools/life/expedition.gd"
## All inputs go through the production touch controller or player. Never
## invoke an encounter handler to complete a scene.
var director
var world
var clock
var results := []
var branch := 0

func arrive_at(id: String, at: Vector3):
	await spawn(at)
	await ticks(8)
	check(director.active!=null and director.active.id==id,"loaded "+id)
	check(p.is_on_floor(),"floor "+id)
	print("ENTER ",id," ",p.position," ",stream.zone)

func look(part: String, frames := 10):
	var room = director.active
	aim_at(room.to_global(room.targets[part][0]))
	await ticks(frames)
	p.life.refresh()
	check(room.point==part and not p.life.prompt.is_empty(),"focus "+room.id+"/"+part+" "+p.life.prompt)
	touch.overlay.sync()
	if not touch.overlay.available("USE"):
		print("NO ACTION ",room.id,"/",part," ",p.life.prompt," ",p.aimed_id()," ",p.ray.get_collision_point() if p.ray.is_colliding() else null)
	check(touch.overlay.available("USE"),"USE "+part)

func input_at(part: String, reverse := false, frames := 10):
	await look(part,frames)
	if reverse: check(touch.overlay.available("REWIND"),"REWIND "+part)
	if branch==0: tap("REWIND" if reverse else "USE")
	else: keyboard(KEY_R if reverse else KEY_E)
	await ticks(10)
	actions+=1

func result(key: String):
	var r = director.active
	check(r.outcome==key and director.notes.result(r.id)==key,"decision "+key+" "+r.outcome+" "+p.life.message)
	check(not director.notes.can_undo(r.id),"sealed "+key)
	results.append(r.id+"/"+r.outcome)
	print("RESULT ",results.back()," ",p.life.message)

func winter():
	check(city.travel(0),"north")
	await spawn(Vector3(15,0,.66))
	aim_at(Vector3(15,1.35,-.5))
	keyboard(KEY_E)
	await ticks(22)
	await go(Vector3(15,0,-1.76))
	await go(Vector3(12.93,0,-1.76))
	check(not director.active.open,"off shift")
	check(director.notes.evidence("02")==0 and director.notes.result("02")=="","clean slot")
	var untouched: int = world.events.size()
	await spawn(Vector3(4,0,28))
	check(not director.active and world.events.size()==untouched,"skip")
	await arrive_at("02",Vector3(12.93,0,-1.76))
	for i in 950: p.life.climate._process(.5)
	await ticks(10)
	check(director.active.open,"03:40")
	await look("scale")
	var count: int = world.events.size()
	press("USE",true)
	var cancel := InputEventScreenTouch.new()
	cancel.index = 5
	cancel.canceled = true
	touch.handle_touch(cancel)
	check(count==world.events.size() and director.pending.is_empty(),"canceled bread")
	press("USE",true)
	check(not director.pending.is_empty(),"touch reserved")
	demo.transit.toggle()
	var stopped: float = clock.seconds
	await ticks(14)
	demo.transit.toggle()
	press("USE",false)
	check(count==world.events.size() and director.pending.is_empty() and clock.seconds==stopped,"map discards press")
	press("USE",true)
	var drag := InputEventScreenDrag.new()
	drag.index = 5
	drag.position = Vector2.ONE
	touch.handle_touch(drag)
	press("USE",false)
	check(count==world.events.size() and director.pending.is_empty(),"drag cancellation")
	await input_at("scale")
	check(director.active.step==1 and not director.active.buns[1].visible,"scale empty")
	await look("scale")
	press("REWIND",true)
	touch.handle_touch(cancel)
	check(director.active.step==1 and director.pending.is_empty(),"canceled undo")
	check(world.load_world(),"reload in progress")
	await ticks(13)
	check(director.active.step==1 and not director.active.buns[1].visible,"restored scale")
	await input_at("scale",true)
	check(director.active.buns[1].visible,"bread returned")
	await input_at("scale")
	await input_at("till" if not branch else "scale")
	result(["truth","share"][branch])
	await arrive_at("03",Vector3(0,0,-4.4))
	for i in 2:
		await input_at("bell")
		await input_at("bell",true)
		check(director.active.seen==1 and director.active.step==0,"two knocks")
	check(world.load_world(),"recalled after disk")
	await ticks(12)
	check(director.active.seen==1 and director.active.upper!=null,"landing retained")
	await spawn(Vector3(0,.13,2.5))
	await go(Vector3(-1.1,0,2.5))
	await go(Vector3(-1.1,0,7.26))
	await go(Vector3(1.1,0,7.26))
	await go(Vector3(1.1,0,2.5))
	await go(Vector3(-1.1,0,2.5))
	await input_at("coat" if not branch else "key")
	result(["escort","neighbours"][branch])

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--life-test"):
		quit(2)
		return
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(5)
	world = demo.world
	director = p.life.encounters
	clock = p.life.climate.clock
	world.transient = false
	world.save_slot = "encounter_origin"
	check(world.save_world(),"legacy")
	for i in 2:
		branch = i
		world.save_slot = "encounter_origin"
		check(world.load_world(),"legacy load")
		world.save_slot = "encounters_%d"%i
		await winter()
		await coast()
		await canal_walk()
		await markets()
		await revisit()
	await cross_slots()
	check(results.size()==16 and checks>200,"all alternatives")
	print("ENCOUNTERS ",results," actions ",actions," checks ",checks," failures ",issues.size())
	quit(int(not issues.is_empty()))

func coast():
	check(city.travel(8),"coast")
	city.chapter.visit(2)
	var side := -1. if not branch else 1.
	await arrive_at("09",Vector3(7973.87,0,431.5+side*1.12))
	await input_at("watch")
	check(director.active.step==0,"no instant sightline")
	await input_at("watch",false,92)
	check(director.active.step==branch+1,"reflected text")
	await input_at("watch",true)
	await input_at("watch",false,92)
	await input_at("watch")
	result(["return","drift"][branch])
	city.chapter.visit(1)
	await arrive_at("15",Vector3(8374.,0,29.45))
	await input_at("box")
	for i in 70:
		if director.active.age>=(2.29 if not branch else 3.4): break
		await ticks(4)
	check(director.active.step==1 and director.active.in_gap==(not bool(branch)),"silent beat")
	await input_at("box")
	result(["answer","listen"][branch])

func canal_walk():
	check(city.travel(9),"canal")
	await arrive_at("17",Vector3(12003.37,0,7.42))
	var contacts = p.life.climate.contact.wakes
	var before: int = contacts.hits
	var old: int = world.events.size()
	await look("image")
	press("USE",true)
	check(city.travel(8),"leave gesture")
	press("USE",false)
	await ticks(12)
	check(world.events.size()==old and not director.active,"released in another city")
	check(city.travel(9),"return gesture")
	await arrive_at("17",Vector3(12003.37,0,7.42))
	await input_at("image")
	await ticks(40)
	check(director.active.raised and director.active.gate.position.y>.62,"raised")
	await input_at("image",true)
	await ticks(40)
	check(not director.active.raised and director.active.seen and contacts.hits>before,"reflected again")
	await go(Vector3(12003.,0,11.66))
	await go(Vector3(12008.,0,11.66))
	await input_at("west" if not branch else "east")
	result(["passage","still"][branch])
	await arrive_at("19",Vector3(12032.,0,-18.89))
	await input_at("reel")
	await look("radio")
	check(director.active.slide>.16,"hand to right")
	await look("archive")
	check(director.active.slide<-.16,"hand to left")
	await input_at("reel",true)
	check(director.active.step==0 and director.active.slide==0.,"released spindle")
	await input_at("reel")
	await input_at("radio" if branch else "archive")
	result(["archive","broadcast"][branch])

func markets():
	check(city.travel(10),"market")
	city.night_city.visit(1)
	await arrive_at("25",Vector3(16084.98,0,86.76))
	await ticks(20)
	var r = director.active
	for i in 2:
		await input_at("clock" if i==0 else "seal")
		await ticks(66)
		check(r.letter.position.y<.03 and r.step==1,"fallen")
		await input_at("clock" if i==0 else "seal",true)
		await ticks(66)
		check(r.letter.position.y>.32 and r.seen==1,"caught")
	await input_at("post" if branch else "clock")
	result(["deliver","shelter"][branch])
	var actor = p.life.citizens.live.get("court/1")
	check(actor and actor.life_pause and actor.life_action==(&"adjust" if branch else &"hail"),"patron reaction")
	city.night_city.visit(2)
	await arrive_at("29",Vector3(16215.41,0,92.56))
	await input_at("sheet")
	await input_at("sheet",true)
	check(director.active.inked.visible,"raking light")
	await input_at("wax" if branch else "sheet")
	result(["publish","seal"][branch])

func revisit():
	var size: int = world.events.size()
	var saved: float = clock.seconds
	check(world.save_world() and world.load_world(),"all choices on disk")
	check(is_equal_approx(clock.seconds,saved),"clock unchanged")
	for row in [[0,"02",Vector3(12.93,0,-1.76)],[0,"03",Vector3(0,0,-4.4)],
		[8,"09",Vector3(7973.87,0,430.38)],[8,"15",Vector3(8374,0,29.45)],
		[9,"17",Vector3(12003.37,0,7.42)],[9,"19",Vector3(12032,0,-18.89)],
		[10,"25",Vector3(16084.98,0,86.76)],[10,"29",Vector3(16215.41,0,92.56)]]:
		if city.district!=row[0]: check(city.travel(row[0]),"return "+row[1])
		if row[0]==8: city.chapter.visit(2 if row[1]=="09" else 1)
		if row[0]==10: city.night_city.visit(1 if row[1]=="25" else 2)
		await arrive_at(row[1],row[2])
		var r = director.active
		check(p.life.get_child_count()==1,"single set")
		check(r.outcome==r.answers[branch],"resolved "+r.id)
		match r.id:
			"02": check(is_instance_valid(r.baker)==bool(branch),"baker")
			"03": check(r.ribbon.visible!=bool(branch) and r.upper.visible==bool(branch),"ribbon")
			"09": check((r.letter.position.x<-.4)==bool(branch),"wet envelope")
			"15": check(r.letter.visible==bool(branch),"lid")
			"17": check(r.boat.visible!=bool(branch),"skiff")
			"19": check(r.cover.visible!=bool(branch) and r.counter.visible==bool(branch),"spool")
			"25":
				await ticks(22)
				check(r.reaction==r.outcome and r.latch.visible==bool(branch),"market return")
			"29": check(r.inked.visible!=bool(branch),"print")
	check(world.events.size()==size,"no passive deltas")
	check(city.travel(1),"unload")
	await ticks(24)
	check(not director.active and p.life.get_child_count()==0 and p.life.citizens.leases.is_empty(),"no actors on lease")
	check(world.progress.decisions_v1.size()==8,"bounded decisions")

func cross_slots():
	world.save_slot = "encounters_0"
	check(world.load_world(),"load A")
	# Arrive at a fresh stop with its scheduled commuter waiting under
	# the shelter. Don't spawn inside a moving pedestrian's detour.
	check(city.travel(2),"steelworks stop")
	await ticks(18)
	var id := "north/2/0"
	var contact := "meeting_v1/"+id
	var c = p.life.citizens
	check(c.live.has(id),"local resident")
	var w = c.live[id]
	p.global_position = w.global_position+Vector3.FORWARD*1.55+Vector3.UP*.99
	p.velocity = Vector3.ZERO
	await ticks(10)
	aim_at(w.global_position+Vector3.UP*1.34)
	await ticks(10)
	check(c.focus==id and not p.life.prompt.is_empty(),"resident in reach")
	tap("USE")
	await ticks(10)
	check(world.states.has(contact) and c.describe(id).intent==&"answer","A resident answer")
	check(director.notes.result("25")=="deliver","A seal")
	world.save_slot = "encounters_1"
	check(world.load_world() and not world.states.has(contact),"B excludes A resident")
	check(director.notes.result("25")=="shelter","B seal")
	check(c.leases.is_empty() and not c._recent(id,95.),"no answer from A")
	check(city.travel(9),"sector")
	await ticks(12)
	var prior: Dictionary = director.notes.read("02").duplicate()
	check(world.rewind_sector(),"sector rewind")
	check(director.notes.read("02")==prior and director.notes.result("19")=="broadcast","foreign object and own choice")
	world.save_slot = "encounter_origin"
	check(world.load_world() and not world.progress.has("decisions_v1"),"unversioned progress")
	world.save_slot = "with_registry"
	check(city.travel(0),"checkpoint")
	await arrive_at("03",Vector3(0,0,-4.4))
	world.create_checkpoint()
	var stamp: float = clock.seconds
	var baseline: Array = p.life.climate.state.records.duplicate(true)
	await input_at("bell")
	await input_at("bell",true)
	check(director.notes.evidence("03")==1,"record before restore")
	await arrive_at("03",Vector3(-1.1,3.03,2.5))
	await input_at("key")
	check(director.notes.result("03")=="neighbours","persistent choice")
	world.restore_checkpoint()
	check(is_equal_approx(clock.seconds,stamp) and world.events.is_empty(),"checkpoint clock and queue")
	check(director.notes.result("03")=="neighbours" and director.notes.evidence("03")==0,"checkpoint separates memory from seals")
	for i in 4:
		check(is_equal_approx(baseline[i].film,p.life.climate.state.records[i].film),"front restored "+str(i))
	check(not p.life.climate.journal.commit_decision(director.notes.DECISION+"03","escort"),"cannot overwrite")
	# Restore a checkpoint written by PR105 with no registered encounters.
	world.save_slot = "encounter_origin"
	check(world.load_world() and not world.progress.has("decisions_v1"),"reload legacy origin")
	world.save_slot = "before_registry"
	world.create_checkpoint()
	world.progress.life_checkpoint_v1.scenarios.erase(director.notes.MEMORY)
	check(world.save_world() and world.load_world(),"pre-registry checkpoint")
	await ticks(14)
	await arrive_at("03",Vector3(0,0,-4.4))
	await input_at("bell")
	await input_at("bell",true)
	check(director.notes.evidence("03")==1,"legacy witness")
	world.restore_checkpoint()
	check(director.notes.evidence("03")==0 and director.notes.result("03")=="","no future clue")
