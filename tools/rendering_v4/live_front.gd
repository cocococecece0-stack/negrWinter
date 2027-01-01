extends "res://tools/rendering_v4/civil_boot.gd"
## Run without --fixed-fps. Only the initial world seed is selected.
## No ledger advance, time override, preset selection or new clock.
func journey():
	unlock()
	var key:=-1
	var probe=Plan.new()
	for n in 512:
		probe.sample(n,0.)
		var row:Dictionary=probe.cells[1]
		if row.next.id=="storm" and row.span<=45.:
			key=n
			break
	assert(key>=0)
	var c=director.climate
	game.world.progress.front_seed=key
	c.state.sequence=float(key)*TAU/65536.
	c.clock.worker.sequence=c.state.sequence
	assert(city.travel(8))
	await wait(12)
	var db=game.causal.db
	var tick:int=db.tick
	var start:=Time.get_ticks_msec()
	var due:=start
	var last:float=director.light.mix_state.air.y
	var low:=last
	var peak:=last
	var n:=0
	var jump:=0.
	var ids:=[]
	var span:float=c.forecast.cells[1].span
	print("WALL_FRONT key=",key," duration=",span," initial=",tick)
	while Time.get_ticks_msec()-start<31000 or db.tick-tick<1830:
		await process_frame
		var time:=Time.get_ticks_msec()
		assert(time-start<90000)
		var info:Dictionary=director.air_sample()
		assert(not paused and not info.manual and not info.visual_only and director.photo.token==0)
		assert(director.light.forecast=="" and director.light.hour<0.)
		var rain:float=director.light.mix_state.air.y
		jump=maxf(jump,absf(rain-last))
		peak=maxf(peak,rain)
		low=minf(low,rain)
		last=rain
		n+=1
		if not info.preset in ids:ids.append(info.preset)
		if time>=due:
			due+=5000
			print("WALL_SAMPLE ms=",time-start," tick=",db.tick," id=",info.preset," rain=",rain," exposure=",director.light.mix_state.exposure)
	print("WALL_RESULT ms=",Time.get_ticks_msec()-start," ledger_s=",(db.tick-tick)/60.," samples=",n," ids=",ids," range=",peak-low," max_step=",jump)
	assert(ids.size()>=2 and ids.back()=="storm" and peak-low>.35 and jump<.08)
	finished=true
