extends "res://tools/qa/world_detail_v4/bench.gd"
const Press=preload("res://native/world/details/contact.gd")
const Edge=preload("res://native/world/details/edges.gd")
const G=preload("res://native/country/geo.gd")
var entries:=0
var exits:=0
var costs: Array[int]=[]
var climate_steps:=0

func frame_check(count:int):
	for i in count:
		await physics_frame
		assert(live.life.visitors.size()<=6)
		assert(live.loaded.keys()==live.life.groups.keys())
		for v in live.life.visitors:
			assert(is_instance_valid(v.actor) and v.actor.is_inside_tree())
			for other in live.life.visitors:
				if other!=v: assert(v.actor.global_position.distance_to(other.actor.global_position)>.72)
		costs.append(live.life.last_us)

func pressure():
	var m:=Press.new()
	var span:=Vector2.RIGHT
	for x in [0.,.73,1.67,2.64]:
		for sign_x in [-1.,1.]: m.contact(Vector2(x,.86*sign_x),span,.81,true)
	assert(m.joined==12)
	m.raster(Vector2.ZERO)
	for sign_x in [-1.,1.]:
		for j in 55:
			var point:=Vector2(.048*j,.86*sign_x)
			var cell:=Vector2i((point-m.origin)/m.GRID)
			var idx:=m.field.get_pixelv(cell).r8-1
			assert(idx>=0)
			var s:Vector4=m.stamp[idx]
			assert(s.w<0. and absf(s.y-point.y)<.002 and absf(s.x-point.x)<.25)
	m.contact(Vector2(3.4,0),Vector2.DOWN,1.)
	m.raster(Vector2.ZERO)
	var corner:=Vector2i((Vector2(3.682,.223)-m.origin)/m.GRID)
	assert(m.field.get_pixelv(corner).r8==0)
	var air:=preload("res://native/environment/air_mass.gd").new()
	air.step(0,2,.1)
	m.settle(air,900.)
	m.raster(Vector2.ZERO)
	assert(m.depths.count(0.)==32)
	print("PRESSURE_PASS joins=",m.joined," left/right 110 probes, raster corner and TTL")

func go():
	Engine.physics_ticks_per_second=30 if "--30" in args else 60
	pressure()
	await start()
	live.site_entered.connect(func(_k,_s): entries+=1)
	live.site_left.connect(func(_k): exits+=1)
	live.climate_changed.connect(func(_w,_d): climate_steps+=1)
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	var hz:=Engine.physics_ticks_per_second
	var old:WeakRef
	for cycle in 3:
		assert(city.travel(0,Vector3(-7.86,1,31.)))
		await frame_check(hz)
		assert(live.lid_fitted and live.life.visitors.size()==1 and live.loaded.has("north"))
		for at in [Edge.NEW_LID,Vector3(-8.31,-.09,30.11),Vector3(-10.5,-.09,25.6),Vector3(12.,-.09,1.)]:
			var hit:=Press.support(demo.player.get_world_3d().direct_space_state,at,[demo.player.get_rid()])
			assert(hit.has("normal"),str("Ground ",at))
			var marker:=Press.mount(hit.position,hit.normal,Vector3.FORWARD)
			assert(marker.basis.y.dot(hit.normal)>.9999 and absf(marker.origin.distance_to(hit.position)-.008)<.0001)
			if cycle==0: print("CONTACT ",at," -> ",marker.origin," n=",marker.basis.y)
		var pool=live.life
		var t:float=pool.clock
		paused=true
		for i in 8: await process_frame
		assert(t==pool.clock)
		paused=false
		var id=live.loaded.north.get_instance_id()
		old=weakref(live.loaded.north)
		var v=pool.visitors[0]
		for mode in [2,1,0]:
			demo.get_node("Weather").set_weather(mode)
			await frame_check(hz/3)
			assert(live.wet==(mode==2) and live.dark==(mode==1))
		var rewinds:int=pool.last_rewind
		var a:float=v.walk
		demo.world.rewind_sector()
		assert(pool.last_rewind==rewinds+1)
		camera.rotation.y+=PI
		await frame_check(hz)
		assert(live.loaded.north.get_instance_id()==id and pool.visitors[0]==v and v.walk>=a)
		assert(city.travel(2,Vector3(1996.85,1,29.3)))
		await frame_check(hz*2)
		assert(not old.get_ref() and pool.groups.size()==1 and pool.groups.has("mill"))
		assert(pool.van and is_equal_approx(pool.van.position.z,22.))
		assert(city.travel(2,Vector3(2010.,1,69.)))
		await frame_check(hz*2)
		assert(pool.van.position.z>23.)
		print("REENTRY ",cycle," ",live.metrics()," van ",pool.van.position)
	G.prepare()
	assert(city.travel(0,G.tracks[9][-8]+Vector3.UP))
	await frame_check(hz)
	var train=live.life.train
	assert(train and train.multimesh.instance_count==4)
	train.next_update=0.
	train.advance(1.,city.country.rail)
	assert(train.visible)
	for j in 3:
		var a:Vector3=train.poses[j].origin
		if DisplayServer.get_name()!="headless":
			assert(a.is_equal_approx(train.multimesh.get_instance_transform(j).origin))
		var b:Vector3=train.poses[j+1].origin
		assert(absf(a.distance_to(b)-12.3)<.17)
	train.advance(2.,{"riding":true})
	assert(not train.visible)
	assert(city.travel(0))
	await frame_check(hz)
	assert(live.life.train==null and live.life.wildlife.keys()==["north"])
	assert(exits>=6 and entries>=6 and climate_steps>=9)
	costs.sort()
	print("STRESS_PASS hz=",hz," physics=",costs.size()," entries=",entries," exits=",exits,
		" weather=",climate_steps," pool_us p50=",costs[costs.size()/2]," p95=",costs[floori(costs.size()*.95)]," peak=",costs.back())
	await finish()
