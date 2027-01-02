extends "res://tools/life/meetings.gd"
## Keep the old contact, lease, input, cooldown, rewind and impact assertions.
## District selection at a curb now calls a bus. Travel directly for setup.
func _run():
	if not "--life-test" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	seed(7301)
	var hz:=30 if "--30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=hz
	await launch()
	var c=p.life.citizens
	c.reaction.connect(func(_id,_reason): incidents+=1)
	check(c.sites.size()==28,"registry")
	for zone in 8:
		check(city.travel(zone),"district "+str(zone))
		await ticks(16)
		check(city.district==zone and not city.bus.waiting,"arrival")
		await address("north/%d/%d"%[zone,int(city.STOPS[zone].x>0.)],Vector3.FORWARD*1.55)
	check(city.travel(8),"plaza")
	city.chapter.visit(0)
	await ticks(18)
	var visitor=city.chapter.walkers[11]
	await spawn(visitor.global_position+Vector3.BACK*1.8)
	# Face the approaching guest from ahead, rather than aiming across a
	# moving target for 17 frames (a 57 cm alignment error in rain at 30 Hz).
	await address("plaza/0",Vector3.LEFT*1.89)
	check(city.travel(9),"canal")
	await spawn(Vector3(11980.,0.,-298.3))
	await ticks(22)
	await address("garden",Vector3.FORWARD*1.52)
	city.canal.visit(city,0)
	await ticks(22)
	await address("dock/0",Vector3.FORWARD*1.7)
	check(city.travel(10),"market")
	for i in 3:
		var side:=-1. if i==1 else 1.
		await spawn(Vector3(16000.+100.*i+13.*side,0.,78.+i*8.))
		await ticks(22)
		await address("court/%d"%i,Vector3.LEFT*side*1.59)
	check(not c.describe("garden").active and met.size()==14,"release and addresses")
	print("W11_ADDRESSES ",hz," met=",met.size()," impacts=",incidents," checks=",checks," issues=",issues.size())
	quit(int(not issues.is_empty()))
