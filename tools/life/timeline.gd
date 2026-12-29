extends "res://tools/life/expedition.gd"

func advance(seconds: float):
	var c = p.life.climate
	var end: float = c.clock.seconds+seconds
	while end-c.clock.seconds>.00001: c._process(minf(.5,end-c.clock.seconds))

func _run():
	if not OS.get_cmdline_user_args().has("--life-test") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	await launch()
	demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(8)
	var climate = p.life.climate
	var world = demo.world
	var id := "morozov/north/demo/flat01/door"
	world.create_checkpoint()
	var count: int = world.events.size()
	check(demo.interiors.interact(id),"door")
	await spawn(Vector3(5.,0.,21.))
	p.camera.rotation.x = .81
	await ticks(16)
	check(p.life.reversible,"sector in reach")
	press("REWIND",true)
	await ticks(16)
	press("REWIND",false)
	await ticks(80)
	check(world.events.size()==count+1,"short release")
	press("REWIND",true)
	await ticks(10)
	demo.transit.toggle()
	var frozen: float = climate.clock.seconds
	await ticks(75)
	check(frozen==climate.clock.seconds and world.events.size()==count+1,"pause")
	demo.transit.toggle()
	await ticks(76)
	check(world.events.size()==count+1,"cancel on map")
	press("REWIND",true)
	await ticks(78)
	press("REWIND",false)
	check(world.events.size()==count and not world.states[id].active,"long release")
	advance(241.)
	check(climate.weather.mode==2 and climate.state.preset_for(2)==3,"front arrival")
	check(world.progress.aurelia_night and world.progress.aurelia_rain,"remote night")
	check(city.travel(8),"plaza")
	await ticks(12)
	check(city.chapter.night and city.chapter.raining and climate.state.age>1.,"active front")
	advance(240.)
	check(city.chapter.daytime and not city.chapter.raining and climate.state.preset_for(2)==2,"day and drying")
	check(city.travel(10),"night market")
	await ticks(12)
	advance(242.)
	check(climate.state.region==3 and climate.state.temperature==7.,"night identity")
	check(world.events.is_empty(),"no frame events")
	check(city.travel(0),"winter")
	await ticks(12)
	check(climate.state.mode==1 and climate.state.elapsed>720.,"winter history")
	print("TIMELINE elapsed ",climate.clock.seconds," events ",world.events.size()," checks ",checks," issues ",issues.size())
	quit(int(not issues.is_empty()))
