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
	hud=false
	if live:RenderingServer.render_loop_enabled=false
	else:root.disable_3d=true
	config={"device":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"size":str(root.size),"hud":hud}
	game=load("res://native/morozov_destructible_demo.tscn").instantiate()
	game.sandbox_run=true
	root.add_child(game)
	current_scene=game
	print("PLAY_ENTRY")
	await wait(7)
	director=game.get_node("RenderV4")
	game.world.transient=true
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	game.get_node("MissionHUD").visible=hud
	game.get_node("TouchControls").visible=hud
	game.player.viewmodel.hide()
	city=game.districts
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	var p=game.player
	var points={"exchange":["rain",20.5],"lamps":["aurora",23.6],"north":["blizzard",23.5],"puddle":["rain",17.9],"bow":["sunshower",17.9],"canal":["storm",21.],"water":["held_rain",19.2],"arches":["rain",23.],"bridge":["chrono_storm",23.]}
	for name in ["north","exchange","canal"]:
		if arg("point")!="" and name!=arg("point"): continue
		if name not in ["north","exchange","canal","arches"]:continue
		var cut:Array=VIEWS[name]
		if not city.active or city.district!=cut[0]:assert(city.travel(cut[0]))
		var at:Vector3=city.point(cut[0])
		if cut[0]==10:
			city.night_city.visit(1 if name=="bridge" else 0)
			at=city.night_city.HUB
		p.set_physics_process(false)
		print("SITE ",name)
		cam=p.camera
		p.rotation=Vector3.ZERO
		p.position=at+cut[1]-cam.position
		city.stream(p.position)
		cam.look_at(at+cut[2])
		if name in ["exchange","canal","north"]:
			if cut[0]==9:city.line.sky.select(2)
			if cut[0]==8:city.chapter.set_rain(false,false)
			await record(name,12.,"clear")
		if cut[0]==9:city.line.sky.select(3)
		if cut[0]==8:city.chapter.set_rain(true,false)
		await record(name,points[name][1],points[name][0])
	game.queue_free()
	await wait(12)
	if live:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	print("PAIRED_PASS")
	quit()
