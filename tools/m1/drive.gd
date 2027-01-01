extends "res://tools/m1/qualify.gd"
## The only placement is the start on the requested side. All following
## progress uses the live steering slider, pedals and collision queries.
const Options=preload("res://native/interface/options.gd")
var pad
var held:={}
var hz:=60
var seen:={}
var charts:={}
var limit:=0.
var yielded:=0
var nearest:=INF
var gas_seconds:=0.
var total:=0.
var wide:=0.
var gap_max:=0.

func button(name:String,id:int,down:bool):
	if held.get(id,false)==down:return
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.pressed=down
	e.position=pad.overlay.drive_layout.boxes[name].get_center()
	assert(pad.handle_touch(e))
	held[id]=down

func steer(x:float):
	button("STEER",2,true)
	var r:Rect2=pad.overlay.drive_layout.boxes.STEER
	var e:=InputEventScreenDrag.new()
	e.index=2
	e.position=r.get_center()+Vector2(r.size.x*.36*x,0.)
	assert(pad.handle_touch(e))

func observe():
	var t=w.tour
	assert(w.driving() and root.get_camera_3d()==t.camera)
	var traffic=w.coast_traffic
	charts[w.frame]=true
	assert(traffic and traffic.vans.size()==6)
	for i in traffic.vans.size():
		var van=traffic.vans[i]
		if not van.visible:continue
		var distance:float=van.position.distance_to(t.position)
		if distance<95.:seen[i]=true
		nearest=minf(nearest,distance)
		assert(distance>3.8,str(["overlap",distance,t.position,van.position]))
		assert(traffic.hulls[i].collision_layer==int(van.position.distance_to(w.current())<20.))
	if traffic.braking_for_player>0:yielded+=1
	limit=maxf(limit,absf(t.car.velocity))
	total+=1./hz

func brake():
	button("GAS",4,false)
	button("STEER",2,false)
	button("BRAKE",3,true)
	for i in hz*7:
		await physics_frame
		observe()
		if absf(w.tour.car.velocity)<.08:break
	button("BRAKE",3,false)
	assert(absf(w.tour.car.velocity)<.1)

func route(index:int,goal:int,dir:int):
	var t=w.tour
	var switches:=0
	for n in hz*75:
		var pos:Vector3=t.position
		while pos.distance_squared_to(lane(index+dir,dir))<pos.distance_squared_to(lane(index,dir)):index+=dir
		if (goal-index)*dir<=0:break
		var ahead:=lane(index+dir*2,dir)-pos
		var line:=lane(index+dir,dir)-lane(index-dir,dir)
		var lateral:=absf(line.cross(Vector3.UP).normalized().dot(pos-lane(index,dir)))
		wide=maxf(wide,lateral)
		var grade:=pos.y-lane(index,dir).y
		gap_max=maxf(gap_max,absf(grade))
		assert(lateral<2.7 and absf(grade)<1.,str([pos,index,lateral,grade]))
		var heading:=atan2(-ahead.x,-ahead.z)
		var err:=angle_difference(t.car.heading,heading)
		steer(clampf(-err*3.7,-1.,1.))
		var free:=true
		for van in w.coast_traffic.vans:
			if not van.visible:continue
			var v:Vector3=t.global_basis.inverse()*(van.position-pos)
			if absf(v.x)<2.65 and v.z<0. and v.z> -19.:free=false
		button("GAS",4,free and t.car.velocity<17.)
		if held[4]:gas_seconds+=1./hz
		if switches<2 and n>hz*(4+switches*3) and held[4]:
			var was:bool=t.car.cockpit
			button("VIEW",1,true)
			assert(t.car.cockpit==was)
			button("VIEW",1,false)
			assert(t.car.cockpit!=was and p.touch_move.y<-.9)
			switches+=1
		if n%(hz*10)==0:print("M1 mile ",index," ",pos," v ",t.car.velocity," ",w.frame)
		await physics_frame
		observe()
	assert(switches==2 and (goal-index)*dir<=0,str(["stalled",index,t.position,t.car.velocity]))
	await brake()

func go():
	hz=30 if "--30" in args else 60
	Engine.physics_ticks_per_second=hz
	if not await start():return
	Options.values.analog=1
	var dir:=-1 if "--north" in args else 1
	var begin:=180 if dir<0 else 51
	var end:=55 if dir<0 else 177
	await mount(begin,dir)
	pad=d.get_node("TouchControls")
	pad.overlay.layout()
	print("M1 start ",hz," ",w.frame," ",w.tour.position," ",pad.overlay.drive_layout.boxes.keys())
	await route(begin,end,dir)
	var before:Vector3=w.current()
	var distance:float=w.tour.metres
	print("M1 travel ",[distance,total,limit,nearest,charts,seen,wide,gap_max,yielded])
	assert(distance>560. and charts.size()==2 and seen.size()>=1)
	assert(d.world.save_world() and S.expedition(self)==OK)
	await wait(30)
	d=current_scene
	p=d.player
	w=d.districts.country
	assert(w.driving() and w.current().distance_to(before)<.68 and root.get_camera_3d()==w.tour.camera)
	print("M1_DRIVE_PASS ",hz," ",dir," ",w.current()," ",w.tour.car.spec.key)
	current_scene.queue_free()
	await wait(6)
	quit()
