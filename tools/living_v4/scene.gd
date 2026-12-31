extends "res://tools/life/expedition.gd"
## Mount through the game's real title/Morozov entrypoint, use existing local
## residents and USE input. Travel/time fixtures only skip the campaign.
var manager
var images:=""
var serial:=0
func shot(tag:String):
	if images=="": return
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var img=root.get_texture().get_image()
	if img and not img.is_empty(): img.save_png(images+"/"+tag+".png")
func perform(who:String,op:String)->bool:
	var ctx:Dictionary=manager.context()
	manager.ui_snapshot(ctx)
	for key in manager.life.offers:
		var f:Dictionary=manager.life.offers[key]
		if f.actor!=who or f.op!=op: continue
		serial+=1
		return manager.ui_request({"slot":ctx.slot,"region_id":ctx.region_id,"timeline_id":str(demo.causal.db.generation),"request_id":"qa."+str(serial),"target_ref":key,"kind":f.verb}).status=="accepted"
	return false
func meet(who:String,offset:Vector3):
	var c=p.life.citizens
	var site:String=manager.life.Book.PEOPLE[who][2]
	if not c.live.has(site):
		check(false,"unmounted "+site)
		return
	var actor=c.live[site]
	p.global_position=actor.global_position+offset+Vector3.UP*.99
	p.velocity=Vector3.ZERO
	await ticks(7)
	aim_at(actor.global_position+Vector3.UP*1.34)
	await ticks(10)
	tap("USE")
	await ticks(10)
	aim_at(actor.global_position+Vector3.UP*1.34)
	tap("USE")
	await ticks(7)
	check(not manager.life.event(who,"meet").is_empty(),"USE acquaintance "+who+" focus="+c.focus+" prompt="+p.life.prompt)
	await shot("meet_"+who)
func _run():
	if not OS.get_cmdline_user_args().has("--life-test") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	images=OS.get_environment("NW_LIVING_MEDIA")
	await launch()
	manager=demo.causal.get_node_or_null("Neighborhood")
	if not manager:
		print("FAIL missing coordinator link")
		quit(1)
		return
	if images!="": root.disable_3d=false
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	await meet("alina",Vector3.FORWARD*1.55)
	if not manager.life.event("alina","meet").is_empty():
		var first:String=manager.life.event("alina","meet").event_id
		demo.world.transient=false
		check(demo.world.save_world() and demo.world.load_world(),"production slot save/load")
		check(manager.life.event("alina","meet").event_id==first,"contact after reread")
		var script="res://native/interface/phone/ports.gd"
		if ResourceLoader.exists(script):
			var ports=load(script).new()
			ports.refresh({"field":true,"host":{"scene":demo},"game":demo})
			var messages=ports.records("messages")
			check(ports.provider==manager and not messages.is_empty(),"actual phone ports discovered")
			if messages: check(ports.request("invite",messages[0].id).status=="accepted","production handset invite")
		else: check(perform("alina","invite"),"owner invite")
		demo.causal.db.advance(30.)
		await ticks(6)
		check(perform("alina","visit") or perform("alina","remote"),"rendezvous")
		check(perform("alina","reply"),"reply")
		demo.causal.db.advance(181.)
		check(perform("alina","pair"),"optional romantic invite")
	check(city.travel(8),"travel A")
	city.chapter.visit(0)
	await ticks(18)
	p.position=city.chapter.walkers[11].global_position+Vector3(0,1,1.8)
	await ticks(14)
	await meet("kira",Vector3.BACK*1.58)
	check(city.travel(9),"travel X")
	await spawn(Vector3(11980.,0,-298.3))
	await ticks(22)
	await meet("mei",Vector3.FORWARD*1.52)
	check(city.travel(10),"travel N")
	await spawn(Vector3(16013.,0,78.))
	await ticks(22)
	await meet("vera",Vector3.LEFT*1.59)
	check(city.travel(0),"travel home")
	await spawn(Vector3(-15.,0.,-1.3))
	await ticks(36)
	check(stream.zone=="morozov/flat01" and stream.inside,"flat01 actual interior")
	check(is_instance_valid(manager.kitchen),"physical mug under desk")
	if is_instance_valid(manager.kitchen):
		var f=stream.active
		p.position=f.to_global(Vector3(-.53,.99,1.15))
		p.velocity=Vector3.ZERO
		await ticks(5)
		aim_at(manager.kitchen.cup.global_position+Vector3.UP*.044)
		await ticks(3)
		tap("USE")
		await ticks(3)
		print("TEA message=",p.life.message," original_fixture=",f.aim(p)," hint=",manager.tea_hint())
		check(p.life.message.begins_with("Фарфор") or p.life.message.begins_with("Пальцы"),"USE tea")
		check(perform("alina","dinner"),"voluntary dinner")
		await ticks(36)
		check(manager.kitchen.guest.visible,"second cup appears")
		await shot("home_two_cups")
		demo.causal.db.advance(721.)
		check(perform("alina","home"),"optional household")
		demo.causal.db.advance(721.)
		check(perform("alina","child"),"family chapter")
		await ticks(36)
		check(manager.kitchen.art.visible,"table drawing")
		await shot("family_drawing")
		if images!="" and OS.get_environment("NW_LIVING_FRAMES")=="1":
			for i in 36:
				p.camera.look_at(manager.kitchen.global_position+Vector3(i*.0017,.055,0.))
				await process_frame
				await shot("motion_%03d"%i)
	print("LIVING_SCENE checks=",checks," failures=",issues)
	quit(1 if issues else 0)
