extends "res://tools/rendering_v4/civil_boot.gd"
## Fixed-step CPU soak, no rasterization. A forced front is deliberate here.
## Natural selection runs separately in civil_boot and synoptic_playback.
func rss_mib()->float:
	var out:=[]
	if OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],out)!=0:return -1.
	return float(out[0])/1024.

func _run():
	await boot()
	unlock()
	assert(city.travel(0))
	var p=game.player
	p.position=city.point(0)+Vector3(110.,.98,-91.4)
	p.look_at(city.point(0)+Vector3(121.,3.,-81.))
	city.stream(p.position)
	var c=director.climate
	c.weather.set_weather(2)
	director.present(23.5,"blizzard",true)
	await wait(40)
	var samples:=PackedFloat64Array()
	var high:=0.
	var drops:=0
	var start:int=game.causal.db.tick
	var last_us:=Time.get_ticks_usec()
	var wall:=last_us
	for i in 18000:
		if c.weather.mode!=2:c.weather.set_weather(2)
		await process_frame
		var now:=Time.get_ticks_usec()
		samples.append((now-last_us)*.001)
		last_us=now
		drops=maxi(drops,director.fx.visible_drops)
		assert(not paused and director.light.chosen=="blizzard" and drops<=director.fx.limit)
		if i%900==899:
			var mem:=rss_mib()
			high=maxf(high,mem)
			print("SOAK ",i+1," RSS ",mem," drops ",drops," nodes ",get_node_count()," led ",game.causal.db.tick-start)
			last_us=Time.get_ticks_usec()
	var elapsed:float=float(game.causal.db.tick-start)/60.
	assert(elapsed>=599.98 and drops>0)
	samples.sort()
	print("SOAK_PASS sim_s=",elapsed," elapsed_s=",(Time.get_ticks_usec()-wall)*.000001,
		" frames=",samples.size()," p50_ms=",samples[8999]," p95_ms=",samples[17099],
		" p99_ms=",samples[17819]," max_ms=",samples[-1]," rss_mib=",high," max_near=",drops)
	unload_current_scene()
	await wait(12)
	quit()
