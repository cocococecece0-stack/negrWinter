extends "res://tools/life/expedition.gd"
var met := {}
var incidents := 0

func address(id: String, offset: Vector3):
	var c = p.life.citizens
	if not c.live.has(id):
		check(false,"not bound "+id)
		return
	var w = c.live[id]
	p.global_position = w.global_position+offset+Vector3.UP*.99
	p.velocity = Vector3.ZERO
	await ticks(7)
	aim_at(w.global_position+Vector3.UP*1.34)
	await ticks(10)
	print("MEET ",id," ",p.position," ",p.life.prompt," / ",touch.overlay.chart.door)
	check(c.request(id,&"test",&"demur",1.) and w.life_pause,"actor control")
	check(not c.release(id,&"another") and c.release(id,&"test"),"owner")
	var count: int = demo.world.events.size()
	var level: int = c.live.size()
	tap("USE")
	await ticks(12)
	var state: Dictionary = c.describe(id)
	check(state.intent==&"answer" and w.life_pause,"recognition "+id)
	if state.intent!=&"answer": return
	met[id] = state.memory.offer
	tap("USE")
	check(demo.world.events.size()==count+1,"cooldown")
	tap("REWIND")
	await ticks(10)
	check(demo.world.events.size()==count and c.describe(id).memory.get("time")==null,"undo "+id)
	check(c.live.size()==level,"stable lease")
	p.life.pool.struck.emit("Sack",w.global_position,.81)
	await ticks(12)
	check(c.describe(id).intent==&"listen" and w.life_action==&"demur","impact")
	await ticks(118)
	check(c.describe(id).intent!=&"listen","return to shift")

func _run():
	if not OS.get_cmdline_user_args().has("--life-test") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	await launch()
	var c = p.life.citizens
	c.reaction.connect(func(_id,_reason): incidents+=1)
	check(c.sites.size()==28,"registry")
	for zone in 8:
		if not demo.transit.opened: demo.transit.toggle()
		demo.transit.choose(zone)
		await ticks(12)
		await address("north/%d/%d"%[zone,int(city.STOPS[zone].x>0.)],Vector3.FORWARD*1.55)
	check(city.travel(8),"travel to plaza")
	city.chapter.visit(0)
	await ticks(18)
	var guest = city.chapter.walkers[11]
	p.position = guest.global_position+Vector3(0,1,1.8)
	await ticks(14)
	await address("plaza/0",Vector3.BACK*1.58)
	check(city.travel(9),"travel to canal")
	await spawn(Vector3(11980.,0,-298.3))
	await ticks(22)
	await address("garden",Vector3.FORWARD*1.52)
	city.canal.visit(city,0)
	await ticks(22)
	await address("dock/0",Vector3.FORWARD*1.7)
	check(city.travel(10),"travel to market")
	for i in 3:
		var side := -1. if i==1 else 1.
		await spawn(Vector3(16000.+100.*i+13.*side,0,78.+i*8.))
		await ticks(22)
		await address("court/%d"%i,Vector3.LEFT*side*1.59)
	check(c.describe("garden").active==false,"garden released")
	print("MEETINGS ",met," impacts ",incidents," checks ",checks," issues ",issues.size())
	quit(int(not issues.is_empty()))
