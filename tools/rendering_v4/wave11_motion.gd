extends "res://tools/rendering_v4/wave11_precipitation.gd"
## Actual player / Pacific motion. No position writes after the initial fixture.
func gas(down:bool):
	var pad=d.get_node("TouchControls")
	var e:=InputEventScreenTouch.new()
	e.index=4
	e.pressed=down
	e.position=pad.overlay.drive_layout.boxes.GAS.get_center()
	assert(pad.handle_touch(e))

func go():
	hz=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	seed(420753)
	if not await start(): return
	r=d.get_node("RenderV4")
	var mode:="walk"
	if "pacific" in args:
		mode="pacific"
		await mount(100,1)
		p.toggle_view()
		await wait(18)
		assert(w.tour.car.cockpit and w.driving())
	else:
		assert(d.districts.travel(0))
		await wait(18)
		if "flight" in args:
			mode="flight"
			key(KEY_V,true)
			await wait(2)
			key(KEY_V,false)
			assert(p.flight.enabled)
			if not "--low-flight" in args:
				key(KEY_SPACE,true)
				await wait(5*hz)
				key(KEY_SPACE,false)
				await wait(hz)
				assert(p.flight.enabled)
	var weather:="blizzard" if "blizzard" in args else "storm"
	r.present(15.,weather,true)
	await wait(hz)
	var c:Camera3D=r.view()
	var eye:=c.global_position
	var previous:=eye
	var field=r.precipitation
	var f=r.fx
	var path:=0.
	var covered:=0
	var leaks:=0
	var blank:=0
	var largest:=0.
	var peak:=0
	var start_us:=Time.get_ticks_usec()
	var visible_ms:=0.
	if mode=="pacific":gas(true)
	elif mode=="flight":key(KEY_W,true)
	else:p.touch_move=Vector2(0.,-.74)
	for i in 6*hz:
		if i==3*hz:
			if mode=="pacific":gas(false)
			elif mode=="walk":p.touch_move=Vector2(0.,.74)
		if i==4*hz:r.present(15.,"snow" if weather=="blizzard" else "drizzle",false)
		await physics_frame
		var dist:=previous.distance_to(c.global_position)
		largest=maxf(largest,dist)
		previous=c.global_position
		path+=dist
		if field.ceiling: covered+=1
		elif not field.visible:blank+=1
		var n:=0
		for j in f.limit:
			var q:Vector4=f.particles[j]
			if q.w==0. or not q.y in [5.,6.,7.,8.]: continue
			var gap:=previous.distance_to(f.positions[j])
			if (mode=="pacific" and gap<2.65) or (field.ceiling and gap<4.):leaks+=1
			if c.is_position_in_frustum(f.positions[j]):n+=1
		peak=maxi(peak,n)
		if n>0:visible_ms+=1000./hz
		if i%hz==0:print("WX_PATH ",mode," ",i," ",c.global_position," ",field.visible," ",n," ",r.light.chosen)
	p.touch_move=Vector2.ZERO
	if mode=="flight":key(KEY_W,false)
	var elapsed:=Time.get_ticks_usec()-start_us
	print("WX_MOTION ",mode," ",hz," ",weather," path=",path," max_step=",largest," hidden=",covered," blank=",blank," near_intrusions=",leaks," peak=",peak," frustum_ms=",visible_ms," mean_loop_us=",elapsed/(6.*hz))
	assert(path>2. and largest<4. and peak<=f.limit)
	var phase:Vector3=field.drops
	var clock:float=r.climate.spray.clock
	paused=true
	for i in 12:await process_frame
	assert(field.drops==phase and r.climate.spray.clock==clock)
	paused=false
	var ref:WeakRef=weakref(field)
	current_scene.queue_free()
	await wait(12)
	assert(not ref.get_ref())
	print("WX_MOTION_PASS ",mode)
	quit()
