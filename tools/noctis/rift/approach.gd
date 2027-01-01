extends "res://tools/qa/world_detail_v4/routes.gd"
## Start at a surveyed station on M-2 with a completed canal fixture.
## After travel there are no assignments to player or vehicle transforms.
func key(code:int,down:bool):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run():
	var hz:=30 if "--30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=hz
	root.disable_3d=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(1559,720)
	demo=Demo.instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	city=demo.districts
	p=demo.player
	touch=demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send",
		"xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_belfry":7},true)
	G.prepare()
	assert(G.tracks.size()==13 and G.tracks[1][-1]==G.tracks[5][0])
	var w=city.country
	var station:Vector3=G.tracks[1][-14]
	await arrive(0,station+Vector3(0,1,-2.16))
	assert(w.frame==3 and w.outside and p.is_on_floor())
	w._vehicle()
	var car=w.tour
	var v:Vector3=G.tracks[1][-4]-station
	assert(car.park(station,atan2(-v.x,-v.z)))
	print("M2_STATION ",station," ",w.current()," frame ",w.frame)
	assert(car.board() and w.driving())
	key(KEY_W,true)
	var peak:=0.
	for i in hz*10:
		await physics_frame
		var now:Vector3=w.current()
		assert(now.is_finite() and absf(now.y-68.)<2.)
		peak=maxf(peak,absf(car.car.velocity))
		if now.x>=5919.: break
	key(KEY_W,false)
	key(KEY_SPACE,true)
	for i in hz*7:
		await physics_frame
		if absf(car.car.velocity)<.18: break
	key(KEY_SPACE,false)
	var distance:float=car.position.distance_to(station)
	print("M2_BRAKE position=",car.position," speed=",car.car.velocity," m=",distance," peak=",peak)
	assert(distance>30. and G.margin(G.xz(car.position),3)>=12. and car.leave())
	for i in 24: await physics_frame
	home=city.night_city.HUB
	var road:=G.tracks[1][-1]-G.SHIFT[3]-home
	var gate:=G.tracks[5][-1]-G.SHIFT[3]-home
	var start:Vector3=p.position-home
	await _section("Eastbound",[[start.x+4,start.z],[road.x,road.z],[gate.x,gate.z],[0,20],[0,33]])
	assert(not w.outside and w.frame==3)
	await _section("Westbound",[[0,20],[gate.x,gate.z],[road.x,road.z],[-58,20]])
	assert(w.outside and w.frame==3)
	print("N7_M2_PASS ",hz," Hz walked ",walked," driven ",distance)
	demo.queue_free()
	for i in 6: await process_frame
	quit()
