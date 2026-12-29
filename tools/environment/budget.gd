extends SceneTree
## Paired headless CPU test on the shipping scene. One physics tick per frame
## (--fixed-fps 60). Exclude travel, shader compilation and fixture preparation.
## Measure wall time between engine signals, not the device's GPU frame time.
const XH = preload("res://tools/xinhai_v4/counters.gd")
const N := 180
var demo
var pool
var items := []

func _initialize():
	call_deferred("_run")

func _crowd():
	items.clear()
	# Exercise real streamed tools before the hinged and spring-bound loads.
	for pass_id in 2:
		for batch in pool.batches.values():
			for item in batch.values():
				if not item.node.is_visible_in_tree(): continue
				var tool: bool = item.kind in ["PR_Hammer","PR_Plane","Mallet","Spanner"]
				if tool!=(pass_id==0): continue
				items.append(item)
				if items.size()==16: return
	assert(false,"Not enough streamed classes to stress the pool")

func _sample(label: String, eye: Vector3, target: Vector3, fov: float, stress := false):
	var player = demo.player
	player.set_physics_process(false)
	var camera: Camera3D = player.camera
	player.rotation = Vector3.ZERO
	player.position = eye-camera.position
	demo.districts.stream(player.position)
	camera.fov = fov
	camera.look_at(target)
	for frame in 45: await physics_frame
	if stress: _crowd()
	var tick := PackedInt64Array()
	var physics := PackedInt64Array()
	var busy := 0
	var high := 0
	var rigid := 0
	var bursts := PackedInt64Array()
	for frame in N:
		var start := Time.get_ticks_usec()
		if stress and frame%30==0:
			pool.reset()
			for item in items: pool._strike(item,Vector3(9.,0.,0.))
			assert(pool.active_count()==12)
			bursts.append(Time.get_ticks_usec()-start)
		var count: int = pool.active_count()
		high = maxi(high,count)
		if count==12: busy += 1
		rigid = maxi(rigid,int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
		await process_frame
		var end := Time.get_ticks_usec()
		await physics_frame
		tick.append(Time.get_ticks_usec()-start)
		physics.append(end-start)
	physics.sort()
	tick.sort()
	print("BUDGET ",label," us median/p95 tick ",tick[N/2],"/",tick[170],
		" physics ",physics[N/2],"/",physics[170]," full ",busy,"/",N,
		" limit ",high," active_world_bodies_peak ",rigid," registered ",pool.registered_count())
	if stress:
		print("BURST reset+16 strikes us ",bursts)
		items.clear()
		pool.reset()
		assert(busy==N and pool.active_count()==0)

func _run():
	assert(DisplayServer.get_name()=="headless" and Engine.physics_ticks_per_second==60)
	root.disable_3d = true
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	pool = demo.get_node("Climate/PropResponse")
	assert(city.travel(0))
	demo.get_node("Weather").set_weather(2)
	await _sample("north",Vector3(.7,1.67,15.),Vector3(.1,2.4,-6.),55.)
	assert(city.travel(8))
	city.chapter.set_rain(true,false)
	await _sample("coast",Vector3(8001,1.6,35),Vector3(8004,1.4,19),66.)
	assert(city.travel(9))
	city.line.sky.select(3)
	var view = XH.VIEWS[2]
	await _sample(view[0],XH.HUB+view[1],XH.HUB+view[2],72.)
	assert(city.travel(10))
	demo.get_node("Climate").noctis_mode = 1
	await _sample("court",Vector3(16001,1.55,69),Vector3(16007,3,82),69.)
	await _sample("clutter",Vector3(16014,1.55,79),Vector3(16019,1.1,78),69.,true)
	print("PASS 4 cameras, saturated streamed clutter and release")
	quit()
