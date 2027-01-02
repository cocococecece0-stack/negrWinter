extends "res://tools/m1/qualify.gd"
## Controlled pressure on the Field's live fleet, not a flight or input test.
func go():
	seed(7301)
	var hz:=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	if not await start(): return
	await mount(51,1)
	var f=w.coast_traffic
	var dt:=1./hz
	var s:float=f.station[0]
	var over:Vector3=f.sample(s+24.).origin+Vector3.UP*4.5
	var times:=PackedInt64Array()
	var free:=0.
	var stalled:=0
	var release:=0.
	var min_gap:=INF
	var queue:=INF
	var active:=0
	var crossing:=Vector3.ZERO
	for n in hz*40:
		if n==hz*6:
			free=fposmod(f.station[0]-s,f.circuit)
			crossing=f.sample(f.station[0]+55.).origin
		var on_road:=n>=hz*6 and n<hz*19
		var eye:=over if n<hz*6 else (crossing if on_road else crossing+Vector3.RIGHT*12.)
		var begin:=Time.get_ticks_usec()
		f.advance(dt,eye,null,n>=hz*6)
		times.append(Time.get_ticks_usec()-begin)
		if on_road:
			min_gap=minf(min_gap,f.poses[0].origin.distance_to(eye))
			if f.speed[0]<.1: stalled+=1
			release=f.station[0]
		var seen:=0
		for i in f.vans.size():
			if f.vans[i].visible: seen+=1
			queue=minf(queue,fposmod(f.station[(i+1)%f.station.size()]-f.station[i],f.circuit))
		active=maxi(seen,active)
	var resumed:=fposmod(f.station[0]-release,f.circuit)
	times.sort()
	print("W11_CLEARWAY ",JSON.stringify({"hz":hz,"underpass_m":free,"yield_s":float(stalled)/hz,"distance_m":min_gap,"queue_m":queue,"resumed_m":resumed,"pool":f.vans.size(),"shown":active,"p95_us":times[int(times.size()*.95)],"p99_us":times[int(times.size()*.99)]}))
	var ok:bool=free>55. and stalled>hz*2 and min_gap>4. and queue>7.1 and resumed>95. and f.vans.size()==6
	if ok: print("W11_CLEARWAY_PASS ",hz)
	quit(int(not ok))
