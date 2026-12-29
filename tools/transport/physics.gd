extends SceneTree
## Headless same-seed comparison independent of graphics compilation.
## Measure elapsed CPU-side interval from physics_frame to process_frame.
## Fixed 60 Hz, one physics tick per frame. Includes script and engine work.
func _initialize(): call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	for id in [8,9,10,0]:
		assert(city.travel(id))
		demo.player.set_physics_process(false)
		var origin: Vector3 = city.point(id)
		var stations := [demo.player.position]
		if id==8:
			stations = [origin+Vector3(0,1,15),origin+Vector3(-14,1,39)]
		elif id==9: stations.append(origin+Vector3(18,1,300))
		elif id==0: stations.append(Vector3(0,1,109))
		for at in stations:
			demo.player.position = at
			city.stream(at)
			demo.player.camera.look_at(at+Vector3(6.,2.8,-16.))
			for i in 30: await process_frame
			var samples := PackedInt64Array()
			var frame := Engine.get_physics_frames()
			for i in 180:
				await physics_frame
				var t := Time.get_ticks_usec()
				await process_frame
				samples.append(Time.get_ticks_usec()-t)
			assert(Engine.get_physics_frames()-frame==180)
			samples.sort()
			print("STEP ",id," ",at," median_us=",samples[90]," p95_us=",samples[170])
	demo.queue_free()
	# The mixer consumes queued stops on its own real-time thread.
	# Fixed-fps headless frames alone can finish in under a millisecond.
	var until := Time.get_ticks_msec()+140
	while Time.get_ticks_msec()<until:
		OS.delay_msec(4)
		await process_frame
	quit()
