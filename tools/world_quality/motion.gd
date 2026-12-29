extends "res://tools/horizon/measure.gd"
## Fixed-speed camera dolly, actual game/stream calls. No viewport readback.
## --fixed-fps 60 for continuous motion. --stride samples the same path at
## 4 Hz with 15 fixed physics ticks per rendered step (--fixed-fps 4).
const BLOCK = Vector2i(0,40)
const TARGET = Vector3(29,26,3971)

func _run():
	var stride := 15 if args.has("--stride") else 1
	Engine.max_physics_steps_per_frame = 16
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city = demo.districts
	city.signals = 255
	assert(city.travel(5))
	demo.get_node("Weather").set_weather(0)
	demo.player.set_physics_process(false)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	var cam: Camera3D = demo.player.camera
	var h = city.horizon
	cam.fov = 68.
	var laps := []
	var previous := ""
	var peak := 0
	var transitions := 0
	var stamp := 0
	for tick in range(0,1141,stride):
		var d := 400.-tick/3.
		var eye := Vector3(3,18,TARGET.z-d)
		demo.player.position = eye-cam.position
		city.stream(demo.player.position)
		cam.look_at(TARGET)
		if tick==0:
			for warmup in 32: await process_frame
		if render: await RenderingServer.frame_post_draw
		else: await process_frame
		var now := Time.get_ticks_usec()
		if stamp>0: laps.append((now-stamp)*.001)
		stamp = now
		assert(city.tiles.size()==25 and h.residents.has(BLOCK))
		var sector = h.residents[BLOCK]
		var lot = sector.lots[2]
		assert(lot.id==Vector3i(0,40,2) and lot.position()==Vector3(29,0,3971))
		var detailed: bool = city.tiles.has(BLOCK)
		var state := "shell" if not detailed else ("mid" if sector.simple else "near")
		var cap: int = h.MOUNT+h.Streets.head(lot.seed)
		assert(BLOCK in h.members.get(cap,[]))
		assert((BLOCK in h.members.get(h.HIGH+5,[]))==sector.simple)
		assert((BLOCK in h.members.get(h.WALL,[]))!=detailed)
		if detailed:
			var tile = city.tiles[BLOCK]
			var current = tile.get_meta("parcels")[2]
			assert(current.id==lot.id and current.extent==lot.extent and current.finish==lot.finish)
			assert(tile.get_node("Rooflines").get_child(0).visible!=sector.simple)
		if state!=previous or int(round(d*3)) in [1200,1050,600,450,300,165,135,60]:
			print("DOLLY ",d," ",state," cap=",cap," batches=",h.members.size()," ",h.report())
		if state!=previous: transitions+=1
		previous=state
		peak=maxi(peak,h.residents.size())
	assert(transitions==3 and previous=="near")
	laps.sort()
	print("MOTION_PASS stride=",stride," steps=",laps.size()," cache=",peak," p50/p95/p99 ms ",
		laps[laps.size()/2]," ",laps[ceili(.95*laps.size())-1]," ",laps[ceili(.99*laps.size())-1])
	demo.free()
	for i in 3: await process_frame
	quit()
