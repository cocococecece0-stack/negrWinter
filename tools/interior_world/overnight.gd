extends "res://tools/interior_world/front_door.gd"
## Save routing matrix, using the same act-complete and signal prerequisites
## as interior_world/routes.gd. Includes a genuine cold reconstruction per city.
func _run():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	if not await launch_field(true):
		quit(1)
		return
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	check(demo.mission.completed,"district gate")
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(7)
	for id in ["depot","bay","canal","attic"]:
		var region:int=[0,8,9,10][A.city(id)]
		if region!=0: check(city.travel(region),"permitted route")
		if region==10: city.night_city.visit(2)
		var landing:String=A.DOORS.find_key(id)
		if not await preload("households.gd").enter(self,landing):
			quit(1)
			return
		check(perform("house","movein"),"set household "+id)
		check(perform(id,"coffee"),"brew "+id)
		await ticks(36)
		var cup_id:String=manager.life.event(id,"coffee").event_id
		var old:WeakRef=weakref(stream.active)
		var room=stream.active
		await go(room.to_global(Vector3(3.57,0,5.25)))
		await use_at(room.to_global(room.LAMP))
		if room.door:
			await go(room.to_global(Vector3(3.81,0,4.15)))
			await go(room.to_global(Vector3(3.62,0,1.64)))
			await use_at(room.to_global(room.point(2)))
			await ticks(28)
			await go(room.to_global(Vector3(5.72,0,1.608)))
			check(room.slide==1.,"save from bathroom")
		check(demo.world.save_world(),"save "+id)
		if not await launch_field(false) or stream.zone!="home/"+id:
			push_error("wrong address on Continue "+id)
			quit(1)
			return
		room=stream.active
		check(not old.get_ref() and city.district==region and p.is_on_floor() and p.is_physics_processing(),"resume on safe side "+id)
		check(manager.kitchen.liquid.visible and manager.life.event(id,"coffee").event_id==cup_id,"same cup event")
		check(A.BOOK.address(manager.life)==id,"house identity")
		check(not room.lounge.visible and (not room.door or room.slide==1.),"physical state restored")
		demo.world.rewind_sector()
		await ticks(52)
		check(room.lounge.visible and (not room.door or room.slide==0.),"physical sector rewind")
		check(manager.life.event(id,"coffee").get("event_id")==cup_id,"household event retained")
		await use_at(room.to_global(room.EXIT))
		check(stream.zone==landing and p.is_on_floor(),"exit after rewind "+id)
		print("RESTORED ",id," ",cup_id," -> ",stream.zone)
	print("OVERNIGHT checks=",checks," issues=",issues)
	quit(int(not issues.is_empty()))
