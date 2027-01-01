extends "res://tools/m1/drive.gd"
## Free-drive regression. No relocation, calendar writes, dialogue flags,
## forced AI positions or simulation acceleration after the start.
const Bridge=preload("res://native/country/salt_bridge.gd")

func tap(key:String):
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.position=root.get_visible_rect().size*pad.ACTIONS[key]
		e.index=7
		e.pressed=down
		assert(pad.handle_touch(e))

func walk(target:Vector3):
	for i in hz*8:
		var delta:Vector3=target-w.current()
		delta.y=0.
		if delta.length()<.24:break
		var rel:Vector3=p.global_basis.inverse()*delta
		p.touch_move=Vector2(rel.x,rel.z).limit_length(.77)
		await physics_frame
	p.touch_move=Vector2.ZERO
	await wait(4)
	assert(G.xz(w.current()).distance_to(G.xz(target))<.32,str(["path",w.current(),target]))

func face(pos:Vector3):
	p.camera.look_at(pos-G.SHIFT[w.frame])
	p.ray.force_raycast_update()
	await wait(6)
	pad.overlay.sync()

func pull_over():
	var t=w.tour
	var index:=27
	for k in hz*36:
		var at:Vector3=t.position
		while at.distance_to(lane(index+1,1))<at.distance_to(lane(index,1)):index+=1
		var dist:float=(lane(54,1)-at).dot(forward_at_bay())
		if dist<.8+pow(t.car.velocity,2.)/15.:break
		var r:=Bridge.right(index+2)
		var to:=lane(index+2,1)+r*4.54*smoothstep(47.,54.,float(index+2))-at
		steer(clampf(-angle_difference(t.car.heading,atan2(-to.x,-to.z))*3.9,-1.,1.))
		var speed:=minf(12.,3.+maxf(0.,dist)*.16)
		button("GAS",4,t.car.velocity<speed)
		button("BRAKE",3,t.car.velocity>speed+1.2)
		await physics_frame
		observe()
	await brake()
	var r:=Bridge.right(54)
	var offset:=r.dot(t.position-G.tracks[0][54])
	print("BAY at=",t.position," offset=",offset," distance=",t.metres)
	assert(offset>6.45 and offset<9.1)
	button("EXIT",6,true)
	button("EXIT",6,false)
	await wait(hz*2)
	assert(not w.driving() and p.is_on_floor())

func forward_at_bay()->Vector3:
	return Vector3.UP.cross(Bridge.right(54))

func post():
	var t=w.tour
	var r:=Bridge.right(56)
	var f:=forward_at_bay()
	var dock:=Bridge.radio()
	var provider=d.causal.get_node("Neighborhood")
	var row:Dictionary=d.causal.network.zones[Bridge.AXIS]
	assert(dock.distance_to(row.point)<6.)
	var out:Vector3=w.current()
	if (out-t.position).dot(r)<0.:
		await walk(out+f*3.44)
		await walk(t.position+f*3.44+r*2.)
	await walk(dock-r*1.63)
	await face(dock)
	print("RADIO ",w.current()," ",w.at_radio()," ",pad.overlay.chart.door," ",provider.distances())
	assert(w.at_radio() and pad.overlay.chart.door=="Ответить по рации")
	tap("USE")
	await wait(6)
	assert(not provider.life.event("nikita","meet").is_empty() and not w.at_radio())
	assert(not w.use_radio())
	await wait(hz*6)
	# Actual phone messages available after the introduction.
	var hub=pad.overlay.hub
	hub.open("phone")
	assert(paused and hub.surface.items.has("app/messages"))
	hub.surface.choose("app/messages")
	assert(hub.surface.stream.size()>0)
	hub.close()
	assert(not paused)
	# Inspect / localized restoration at the adjacent existing sign.
	await walk(row.point-f*1.97+r*.41)
	await face(row.point+Vector3.UP*.98)
	assert(p.aimed_id()==row.id,p.aimed_id())
	assert(p.damage_aimed())
	await wait(6)
	var root_id:String=d.causal.last_hit(row.id)
	assert(root_id and d.causal.responders.has(row.id))
	assert(p.rewind_aimed())
	await wait(8)
	assert(not d.causal.last_hit(row.id) and not provider.life.event("nikita","meet").is_empty())
	print("POST meet+phone+restore ",root_id," at ",w.current())
	var door:Vector3=t.position+t.global_basis.x*2.03
	await walk(door)
	await face(t.position+Vector3.UP)
	assert(w.near_car() and p.interact_aimed() and w.driving())
	await wait(hz*2)
	assert(pad.touches.is_empty() and p.touch_move.is_zero_approx())

func go():
	hz=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	if not await start():return
	Options.values.analog=1
	await mount(27,1)
	pad=d.get_node("TouchControls")
	pad.overlay.layout()
	await pull_over()
	await post()
	# Pull out of the lay-by gradually before the normal lane test.
	for i in hz*9:
		var t=w.tour
		var toward:Vector3=lane(59,1)-t.position
		if toward.dot(forward_at_bay())<5.:break
		steer(clampf(-angle_difference(t.car.heading,atan2(-toward.x,-toward.z))*3.9,-1.,1.))
		button("GAS",4,t.car.velocity<7.)
		await physics_frame
		observe()
	await route(58,174,1)
	var before:Vector3=w.current()
	var metres:float=w.tour.metres
	assert(metres>700. and d.world.save_world())
	assert(S.expedition(self)==OK)
	await wait(30)
	var live=current_scene
	assert(live.districts.country.driving() and before.distance_to(live.districts.country.current())<.68)
	assert(not live.causal.get_node("Neighborhood").life.event("nikita","meet").is_empty())
	assert(live.causal.last_hit(Bridge.AXIS).is_empty())
	print("M1_STOP_PASS hz=",hz," metres=",metres," seen=",seen," continued=",before)
	current_scene.queue_free()
	await wait(6)
	quit()
