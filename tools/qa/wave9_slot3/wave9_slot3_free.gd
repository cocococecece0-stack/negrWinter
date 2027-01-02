extends "res://tools/qa/wave9_slot3/wave9_slot3_road.gd"
## Optional M-1 outing. Only the initial expedition unlock and placement use
## the existing M-1 fixture. No route, calendar or event writes after mount.
var metres_walked := 0.
var foot_steps := 0
var foot_times := PackedInt64Array()
var old_pool:WeakRef
var stop_id := ""
var begin_frame := 0

func continuation(index:int):
	var before:Vector3 = w.current()
	var previous:WeakRef = weakref(w.coast_traffic)
	var key:String = w.tour.car.spec.key
	assert(d.world.save_world() and S.expedition(self)==OK)
	await wait(36)
	d=current_scene
	p=d.player
	w=d.districts.country
	pad=d.get_node("TouchControls")
	pad.overlay.layout()
	held.clear()
	var record:Dictionary=d.causal.get_node("Neighborhood").life.event("nikita","meet")
	assert(not record.is_empty() and record.event_id==stop_id)
	assert(d.causal.last_hit(Bridge.AXIS).is_empty())
	assert(w.driving() and w.tour.car.spec.key==key and before.distance_to(w.current())<.68)
	assert(previous.get_ref()==null and w.coast_traffic.vans.size()==6)
	assert(pad.touches.is_empty() and p.touch_move.is_zero_approx() and w.tour.camera.current)
	# Instance ids must change across reload, but each field still owns one pool.
	pool.clear()
	poses.clear()
	print("RESUME ",index," ",w.current()," ",record.event_id," car=",key)

func luggage():
	var car=w.tour
	var aft:Vector3=car.basis.z
	var side:Vector3=car.basis.x*signf(car.basis.x.dot(w.current()-car.position))
	await walk(car.position+side*1.91+aft*3.08)
	await walk(car.position+aft*3.03)
	await face(car.position+Vector3.UP)
	print("LUGGAGE_PROBE ",car.to_local(p.global_position)," ",w.near_car())
	assert(w.near_car() and p.interact_aimed())
	await wait(hz+6)
	assert(car.car.hold.amount>.98 and not w.driving())
	assert(p.interact_aimed())
	await wait(hz+6)
	assert(car.car.hold.amount==0. and car.car.hold.key.is_empty())
	await walk(car.position+car.basis.x*1.94+aft*3.05)
	await walk(car.position+car.basis.x*1.94)
	print("LUGGAGE_PASS")

func foot_stick(down:bool):
	var event:=InputEventScreenTouch.new()
	event.position=pad.stick_center(root.get_visible_rect().size)
	event.index=8
	event.pressed=down
	assert(pad.handle_touch(event))

func promenade(first:int,last:int,dir:int):
	var screen:=root.get_visible_rect().size
	var drag:=InputEventScreenDrag.new()
	drag.index=8
	var shoulder:=G.widths[0]*.5-1.16
	foot_stick(true)
	var prev:=Time.get_ticks_usec()
	for index in range(first,last+dir,dir):
		var target:Vector3=G.tracks[0][index]+Bridge.right(index)*shoulder
		for step in hz*7:
			var at:Vector3=w.current()
			var gap:=target-at
			gap.y=0.
			if gap.length()<.27:break
			var local:Vector3=p.global_basis.inverse()*gap.normalized()
			drag.position=pad.stick_center(screen)+pad.stick_radius(screen)*Vector2(local.x,local.z)*(.12+.88*.274)
			assert(pad.handle_touch(drag))
			await physics_frame
			var now:=Time.get_ticks_usec()
			foot_times.append(now-prev)
			prev=now
			metres_walked+=w.current().distance_to(at)
			foot_steps+=1
			if foot_steps%hz==0:
				peak_nodes=maxi(peak_nodes,get_node_count())
				peak_memory=maxi(peak_memory,OS.get_static_memory_usage())
				assert(w.coast_traffic and w.coast_traffic.vans.size()==6 and not w.driving())
				assert(w.tour.visible and old_pool.get_ref()==w.coast_traffic)
		assert(G.xz(target).distance_to(G.xz(w.current()))<.38,str(["missed shoulder",index,w.current(),target]))
		if index%15==0:
			print("WALK ",index," ",w.current()," m=",metres_walked," step=",foot_steps)
	foot_stick(false)
	assert(p.touch_move.is_zero_approx())
	await wait(3)

func second_echo():
	var row:Dictionary=d.causal.network.zones[Bridge.AXIS]
	var r:=Bridge.right(56)
	var f:=forward_at_bay()
	await walk(row.point-f*1.97+r*.41)
	await face(row.point+Vector3.UP*.98)
	assert(p.aimed_id()==row.id and p.damage_aimed())
	await wait(6)
	assert(not d.causal.last_hit(row.id).is_empty() and p.rewind_aimed())
	await wait(8)
	assert(d.causal.last_hit(row.id).is_empty() and not w.use_radio())
	print("SECOND_ECHO_PASS ",w.current())

func go():
	seed(7301)
	hz=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	if not await start():return
	Options.values.analog=1
	await mount(27,1)
	pad=d.get_node("TouchControls")
	pad.overlay.layout()
	begin_frame=Engine.get_physics_frames()
	old_pool=weakref(w.coast_traffic)
	await pull_over()
	var first:float=w.tour.metres
	await luggage()
	var door:Vector3=w.tour.position+w.tour.basis.x*2.03
	if not "--short" in args:
		await walk(door+forward_at_bay()*3.6)
		await walk(G.tracks[0][56]+Bridge.right(56)*5.84)
		await promenade(57,135,1)
		await promenade(134,56,-1)
		await walk(door+forward_at_bay()*3.6)
		await walk(door)
		assert(metres_walked>765. and foot_steps>hz*535)
	assert(d.causal.get_node("Neighborhood").life.event("nikita","meet").is_empty())
	await post()
	stop_id=d.causal.get_node("Neighborhood").life.event("nikita","meet").event_id
	await continuation(1)
	button("EXIT",6,true)
	button("EXIT",6,false)
	await wait(hz*2)
	assert(not w.driving())
	var right:=Bridge.right(56)
	if (w.current()-w.tour.position).dot(right)<0.:
		await walk(w.current()+forward_at_bay()*3.44)
		await walk(w.tour.position+forward_at_bay()*3.44+right*2.)
	await second_echo()
	await walk(w.tour.position+w.tour.basis.x*2.03)
	await face(w.tour.position+Vector3.UP)
	assert(w.near_car() and p.interact_aimed() and w.driving())
	await wait(hz*2)
	for i in hz*9:
		var t=w.tour
		var toward:Vector3=lane(59,1)-t.position
		if toward.dot(forward_at_bay())<5.:break
		steer(clampf(-angle_difference(t.car.heading,atan2(-toward.x,-toward.z))*3.9,-1.,1.))
		button("GAS",4,t.car.velocity<7.)
		await physics_frame
		observe()
	await route(58,174,1)
	var driven:float=first+w.tour.metres
	assert(driven>700.)
	await continuation(2)
	var seconds:=float(Engine.get_physics_frames()-begin_frame)/hz
	if not "--short" in args:
		foot_times.sort()
		assert(seconds>=600. and seconds<=900.)
		print("FOOT_US ",foot_times[foot_steps/2]," ",foot_times[int(.95*foot_steps)]," ",foot_times[int(.99*foot_steps)]," ",foot_times[-1])
	print("WAVE9_SLOT3_FREE_PASS ",hz," sim_s=",seconds," walk=",metres_walked," drive=",driven," meet=",stop_id)
	current_scene.queue_free()
	await wait(10)
	quit(0)
