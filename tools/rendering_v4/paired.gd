extends "res://tools/rendering_v4/route.gd"
## Reuse the actual scene cameras. Disable automatic rendering between
## measurements so this can run on a software renderer. No UI replacement.
var hud:=true

func record(label:String,h:float,preset:String):
	director.present(h,preset,true)
	await wait(7)
	assert(director.light.chosen==preset)
	if not live:return
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	await wait(2)
	emit_row(label,0,preset,h)

func _run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-rv4-") and "--disposable" in args)
	hud=not args.has("--clean")
	if live:RenderingServer.render_loop_enabled=false
	else:root.disable_3d=true
	config={"device":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"size":str(root.size),"hud":hud}
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await wait(7)
	game=current_scene
	assert(game.has_node("RenderV4"))
	game.ui.toggle("")
	game.ui.visible=hud
	director=game.get_node("RenderV4")
	cam=game.cam
	game.set_physics_process(false)
	if arg("point") in ["","atlas"]:
		cam.position=game.points[2]+Vector3(8,15,70)
		cam.look_at(game.points[2]+Vector3.UP*9.)
		await record("forge",12.,"clear")
		cam.position=Vector3(25.,137.,102.)
		cam.look_at(game.points[2]+Vector3.UP*21.)
		await record("clouds",17.7,"breakthrough")
	game.set_physics_process(true)
	game.command(KEY_M)
	game.command(KEY_8)
	await wait(10)
	game=current_scene
	assert(game.has_node("Mission") and game.has_node("RenderV4"))
	director=game.get_node("RenderV4")
	game.world.transient=true
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	game.get_node("MissionHUD").visible=hud
	game.get_node("TouchControls").visible=hud
	city=game.districts
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	var p=game.player
	var points={"lamps":["aurora",23.6],"north":["blizzard",23.5],"puddle":["rain",17.9],"bow":["sunshower",17.9],"canal":["storm",21.],"water":["held_rain",19.2],"arches":["rain",23.],"bridge":["chrono_storm",23.]}
	for name in points:
		if arg("point")!="" and name not in arg("point").split(","):continue
		var cut:Array=VIEWS[name]
		if not city.active or city.district!=cut[0]:assert(city.travel(cut[0]))
		var at:Vector3=city.point(cut[0])
		if cut[0]==10:
			city.night_city.visit(1 if name=="bridge" else 0)
			at=city.night_city.HUB
		p.set_physics_process(false)
		cam=p.camera
		p.rotation=Vector3.ZERO
		p.position=at+cut[1]-cam.position
		city.stream(p.position)
		cam.look_at(at+cut[2])
		if name in ["puddle","canal","north"]:
			if cut[0]==9:city.line.sky.select(2)
			if cut[0]==8:city.chapter.set_rain(false,false)
			await record(name,12.,"clear")
		if cut[0]==9:city.line.sky.select(3)
		if cut[0]==8:city.chapter.set_rain(true,false)
		await record(name,points[name][1],points[name][0])
	if arg("point") in ["","road"]:
		assert(city.travel(0))
		p.set_physics_process(false)
		city.country.resume({"version":1,"x":-1998.,"z":6110.,"frame":0,"yaw":PI})
		assert(city.country.outside)
		cam=p.camera
		p.rotation.y=PI
		cam.rotation=Vector3(-.08,0.,0.)
		await wait(16)
		await record("road",16.,"sleet")
	if arg("point") in ["","cabin"]:
		p.set_physics_process(true)
		assert(city.travel(0))
		game.get_node("Weather").set_weather(2)
		p.position=Vector3(-1998,1,6033)
		p.rotation.y=PI
		await wait(20)
		assert(city.country.call_car())
		assert(p.interact_aimed() and city.country.driving())
		if not city.country.tour.car.cockpit:p.toggle_view()
		assert(city.country.tour.car.cockpit)
		cam=city.country.tour.camera
		assert(cam==root.get_camera_3d())
		await wait(32)
		await record("cabin",23.55,"blizzard")
	game.queue_free()
	await wait(12)
	if live:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	print("PAIRED_PASS")
	quit()
