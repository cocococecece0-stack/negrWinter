extends "res://tools/rendering_v4/civil_boot.gd"
## Fixed-step CPU soak. Optional sparse, synchronous raster samples. A forced front is deliberate here.
## Natural selection runs separately in civil_boot and synoptic_playback.
func rss_mib()->float:
	var out:=[]
	if OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],out)!=0:return -1.
	return float(out[0])/1024.

func _run():
	var stride:=int(arg("raster-step","0"))
	if live:
		assert(stride>0 and stride<=900)
		RenderingServer.render_loop_enabled=false
	await boot()
	if live:root.disable_3d=false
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
	var draws:=PackedFloat64Array()
	if live:
		# Warm shader and texture uploads separately. Do not include
		# readback or the first shader compilation in the steady sample.
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		print("DEVICE ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",root.size)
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
		if live and (i+1)%stride==0:
			var then:=Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			var ms:float=(Time.get_ticks_usec()-then)*.001
			var kind:=Viewport.RENDER_INFO_TYPE_VISIBLE
			var calls:=root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			assert(calls>0)
			draws.append(ms)
			print("RASTER ",i+1," ms ",ms," calls ",calls," triangles ",root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			last_us=Time.get_ticks_usec()
		if i%900==899:
			var mem:=rss_mib()
			high=maxf(high,mem)
			print("SOAK ",i+1," RSS ",mem," drops ",drops," nodes ",get_node_count()," led ",game.causal.db.tick-start)
			last_us=Time.get_ticks_usec()
	var elapsed:float=float(game.causal.db.tick-start)/60.
	assert(elapsed>=599.98 and drops>0)
	if live:
		draws.sort()
		print("DRAW_PASS n=",draws.size()," p50_ms=",draws[ceili(.5*draws.size())-1],
			" p95_ms=",draws[ceili(.95*draws.size())-1]," p99_ms=",draws[ceili(.99*draws.size())-1])
	samples.sort()
	print("SOAK_PASS sim_s=",elapsed," elapsed_s=",(Time.get_ticks_usec()-wall)*.000001,
		" frames=",samples.size()," p50_ms=",samples[8999]," p95_ms=",samples[17099],
		" p99_ms=",samples[17819]," max_ms=",samples[-1]," rss_mib=",high," max_near=",drops)
	unload_current_scene()
	await wait(12)
	quit()
