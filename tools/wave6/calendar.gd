extends "res://tools/life/expedition.gd"
## Drive only the production causal step faster. The field still owns its
## physics, weather listeners, changes of chart, camera and presentation.
func _run():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or "--disposable" not in OS.get_cmdline_user_args():
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(14)
	var core=demo.causal
	var climate=demo.get_node("Climate")
	var render=demo.get_node("RenderV4")
	var tick0:int=core.db.tick
	var noon:=fposmod(12.+float(tick0)/1800.,24.)
	print("CLOCK_INITIAL civil=",noon," scene=",render.light.star_hour)
	assert(absf(noon-render.light.star_hour)<.05,"The live sky and household must share one day")
	core.set_physics_process(false)
	demo.world.transient=false
	demo.world.create_checkpoint()
	var memory=demo.world.progress.climate_v2.duplicate(true)
	var seed_id:int=demo.world.progress.front_seed
	var zones:={}
	var modes:={}
	var night:=0
	var day:=0
	var seen:={}
	var hours:=0
	for i in 72:
		if i%12==0:
			assert(city.travel([0,8,9,10,9,0][i/12]))
			await ticks(8)
		await physics_frame
		core._clock(30.)
		core._clock(30.)
		await process_frame
		await process_frame
		hours+=1
		assert(core.db.tick==tick0+hours*1800 and absf(climate.clock.seconds-float(core.db.tick)/60.)<.001)
		var region:String=core.current_region()
		var row:Dictionary=core.get_projection("time",region)
		var hour:float=fposmod(noon+hours,24.)
		assert(absf(row.hour-hour)<.001 and row.seed==seed_id and row.tick==core.db.tick)
		assert(climate.state.region==demo.districts.country.frame)
		for id in core.R.IDS:
			assert(core.get_projection("time",id).tick==row.tick)
		if region!="NOCTIS": assert(absf(render.light.star_hour-hour)<.02)
		if hour>20 or hour<5: night+=1
		if hour>8 and hour<16: day+=1
		zones[region]=true
		modes[render.light.chosen]=true
		seen[climate.state.records[0].mode]=true
		if i%12==11: print("CLOCK_HOUR ",hours," ",region," h=",hour," preset=",render.light.chosen," elapsed=",climate.state.elapsed)
	assert(night>20 and day>17 and modes.size()>=5 and seen.size()==3 and zones.size()==4)
	for row in climate.state.records:
		assert(row.elapsed>=2158. and row.elapsed<2165.,"unloaded reservoir failed to follow the world")
	var saved:=core.Disk.encode(core.db) as Dictionary
	var token:int=render.begin_photo({"hour":1.5,"preset":"storm","blend":0.})
	assert(token>0 and demo.world.save_world())
	await ticks(3)
	assert(render.end_photo(token) and core.Disk.encode(core.db)==saved)
	assert(demo.world.load_world() and core.db.tick==tick0+72*1800)
	assert(core.get_projection("time","MOROZOV").seed==seed_id and render.light.hour<0.)
	demo.world.restore_checkpoint()
	assert(core.db.tick==tick0 and core.db.generation==2 and not demo.world.save_failed)
	assert(absf(climate.state.records[0].elapsed-memory[0].elapsed)<.05)
	assert(demo.world.load_world() and core.db.tick==tick0 and core.db.generation==2)
	assert(absf(climate.clock.seconds-float(tick0)/60.)<.001)
	unload_current_scene()
	for i in 8: await process_frame
	assert(get_node_count()==1)
	print("CALENDAR_PASS hz=",Engine.physics_ticks_per_second," hours=",hours," regions=",zones," visual=",modes.keys()," automatic=",seen)
	quit()
