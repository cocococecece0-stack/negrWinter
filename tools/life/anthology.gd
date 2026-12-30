extends "res://tools/life/encounters.gd"
var resume := false
var address: Vector3
var args := OS.get_cmdline_user_args()

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not args.has("--life-test"):
		quit(2)
		return
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(6)
	world = demo.world
	director = p.life.encounters
	clock = p.life.climate.clock
	world.transient = false
	world.save_slot = "anthology_origin"
	resume = args.has("--resume")
	if not resume: check(world.save_world(),"legacy")
	AudioServer.set_bus_mute(0,true)
	for i in 2:
		branch = i
		var slot := "anthology_%d"%i
		world.save_slot = slot if resume else "anthology_origin"
		check(world.load_world(),"load")
		world.save_slot = slot
		for f in [north,lagoon,quays,rites]:
			if not args.has("--city") or args.has(str(f.get_method())): await f.call()
		if not resume: check(world.save_world(),"save")
	print("ANTHOLOGY resume=",resume," actions=",actions," results=",results," checks=",checks," issues=",issues.size())
	quit(int(not issues.is_empty()))

func route(zone: int, key: String, start: Vector3, end: Vector3, visit := -1):
	print("START ",key)
	if city.district!=zone: check(city.travel(zone),"travel "+key)
	if visit>=0:
		if zone==8: city.chapter.visit(visit)
		else: city.night_city.visit(visit)
	for row in director.ROWS[zone]:
		if row[0]==key: address = row[1]
	await spawn(address+start)
	await stride_to(end)
	await ticks(10)
	check(director.active!=null and director.active.id==key and p.is_on_floor(),"lease "+key)
	print("ARRIVE ",key," ",p.position)
	if not director.active: quit(1)

func stride_to(offset: Vector3):
	await go(address+offset)
	check(p.is_on_floor() and absf(p.position.y-address.y-.9)<.35,"safe approach")

func back():
	var r = director.active
	result(r.answers[branch])
	check(r.trace!=null and r.trace.is_visible_in_tree(),"visible "+r.id)
	check(r.focus()=="" or r.hint(r.focus())=="","sealed")
	print("TRACE ",r.id," ",r.trace.name," ",r.trace.position)

func north():
	await route(1,"01",Vector3(-2.36,0,-6),Vector3(-2.36,0,0))
	await stride_to(Vector3(0,0,-.21))
	if not resume:
		await input_at("glass")
		await input_at("glass",true)
		check(director.active.writing.visible,"restored lettering")
		for j in 90:
			if fposmod(clock.seconds,17.)<8.: break
			await ticks(9)
		await input_at("stop" if not branch else "case")
	back()
	await stride_to(Vector3(2.4,0,-.21))
	await stride_to(Vector3(2.4,0,-3.5))
	await route(6,"04",Vector3(0,0,-7),Vector3(0,0,-2))
	if not resume:
		await ticks(165)
		await input_at("scarf",false,88)
		await stride_to(Vector3(3.1 if branch else -1.75,0,-1.35))
		await ticks(325 if branch else 15)
		await input_at("nest" if branch else "keeper")
	back()
	await route(4,"06",Vector3(0,0,-8),Vector3(0,0,-3.56))
	if not resume: await input_at("ear")
	await stride_to(Vector3(0,0,-1.19))
	if not resume:
		await input_at("ear")
		await input_at("answer" if branch else "cord")
	back()

func lagoon():
	await route(8,"10",Vector3(0,0,-7),Vector3(0,0,-2.21),3)
	if not resume:
		var first := "port" if not branch else "starboard"
		await input_at(first)
		await ticks(52)
		check(absf(director.active.heel)>.17,"list")
		await input_at(first)
		check(director.active.step==branch+1,"cannot trim with taut line")
		await input_at("starboard" if not branch else "port")
		await ticks(53)
		await input_at(first)
	back()
	await route(8,"13",Vector3(-1.97,0,-8),Vector3(-1.97,0,-2.52),0)
	if not resume:
		await input_at("left",false,64)
		await stride_to(Vector3(1.97,0,-2.52))
		await input_at("right",false,64)
		await stride_to(Vector3(1.97 if branch else 0.,0,-1.56))
		await input_at("light" if branch else "cellar")
	back()
	await route(8,"14",Vector3(1.73,0,-7),Vector3(1.73,0,-2.37),3)
	if not resume:
		for i in 160:
			if fposmod(clock.seconds,10.)>4.24 and fposmod(clock.seconds,10.)<4.93: break
			await ticks(5)
		await input_at("ring",false,31)
		if branch: await stride_to(Vector3(-2.19,0,-2.37))
		await input_at("porter" if branch else "owner")
	back()

func quays():
	await route(9,"20",Vector3(-7,0,1.55),Vector3(0,0,1.55))
	if not resume:
		await input_at("float",false,54)
		if not branch:
			for j in 90:
				if 3.<fposmod(clock.seconds,5.2) and fposmod(clock.seconds,5.2)<4.: break
				await ticks(6)
			await input_at("line")
			check(director.active.step==1 and director.active.outcome=="","taut line")
			for i in 90:
				if fposmod(clock.seconds,5.2)>.58 and fposmod(clock.seconds,5.2)<1.25: break
				await ticks(6)
		await input_at("bowl" if branch else "line")
	back()
	await route(9,"22",Vector3(-8,0,-2),Vector3(0,0,-2))
	if not resume:
		await ticks(198)
		await input_at("key",false,116)
		await stride_to(Vector3(3.66,0,-1.05))
		await ticks(307)
		await input_at("lock" if branch else "towel")
	back()
	await route(9,"24",Vector3(0,0,-6),Vector3(-1.75,0,-1.73))
	if not resume:
		await input_at("source")
		await stride_to(Vector3(1.75,0,-1.73))
		await input_at("mirror",false,77)
		if branch:
			await stride_to(Vector3(0,0,-1.73))
			await ticks(131)
		await input_at("foot" if branch else "mirror")
	back()

func rites():
	await route(10,"26",Vector3(6,0,-4),Vector3(1.85,0,-1.32),0)
	if not resume:
		await input_at("lamp",false,54)
		await ticks(93)
		await input_at("lamp",true)
		check(director.active.seen==1,"observed substitution")
		await input_at("lamp",false,56)
		await ticks(92)
		await stride_to(Vector3(1.65,0,0))
		await input_at("left" if branch else "right")
	back()
	city.night_city.visit(1)
	var tower = city.night_city.tower
	var state: int = tower.bits
	await spawn(Vector3(16128,0,21.5))
	await go(Vector3(16146,0,21.5))
	await lift_trip(true)
	await go(Vector3(16146,32,26.37))
	await go(Vector3(16154,32,26.37))
	await go(Vector3(16154,32,24.82))
	await go(Vector3(16156,32,24.82))
	await ticks(12)
	check(director.active and director.active.id=="28","upper landing")
	if not resume:
		await input_at("name",false,96)
		await input_at("name",true)
		check(director.active.seen==1,"remember name")
		await input_at("letter" if branch else "bell")
	back()
	check(state==tower.bits,"unchanged campaign")
	await go(Vector3(16154,32,24.82))
	await go(Vector3(16154,32,26.37))
	await go(Vector3(16146,32,26.37))
	await go(Vector3(16146,32,21.5))
	await lift_trip(false)
	await route(10,"30",Vector3(9,0,-8),Vector3(0,0,-1.5),2)
	if not resume:
		check(director.active.shield,"shield")
		await input_at("wax")
		await stride_to(Vector3(4.36,0,-1.62))
		await ticks(246)
		await input_at("ribbon" if branch else "tailor")
	back()

func lift_trip(up: bool):
	var tower = city.night_city.tower
	if branch: keyboard(KEY_E)
	else: tap("USE")
	await ticks(16)
	check(tower.riding,"boarding")
	await ticks(381)
	print("LIFT ",p.position," ",tower.riding)
	check(not tower.riding and p.is_on_floor() and absf(p.position.y-(32.8 if up else .8))<.28,"lift floor")
