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
	await input_at("scale")
	check(director.active.step==1 and not director.active.buns[1].visible,"scale empty")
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
	print("ENCOUNTERS ",results," actions ",actions," checks ",checks," failures ",issues.size())
	quit(int(not issues.is_empty()))
func coast():
	check(city.travel(8),"coast")
	city.chapter.visit(2)
	var side := -1. if not branch else 1.
	await arrive_at("09",Vector3(7973.87,0,431.5+side*1.12))
	await input_at("watch",false,92)
	check(director.active.step==branch+1,"reflected text")
	await input_at("watch",true)
	await input_at("watch",false,92)
	await input_at("watch")
	result(["return","drift"][branch])
	city.chapter.visit(1)
	await arrive_at("15",Vector3(8374.,0,29.45))
	await input_at("box")
	while director.active.age<(2.29 if not branch else 3.4) and director.active.step==1: await ticks(4)
	await input_at("box")
	result(["answer","listen"][branch])

func canal_walk():
	check(city.travel(9),"canal")
	await arrive_at("17",Vector3(12003.37,0,7.42))
	var contacts = p.life.climate.contact.wakes
	var before: int = contacts.hits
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
