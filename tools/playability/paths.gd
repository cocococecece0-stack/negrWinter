extends "res://tools/playability/cases.gd"
## Exercise the actual local sheet, including a save made by the pre-HUD build.
func run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--case-test"):
		quit(2)
		return
	root.disable_3d=true
	assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
	await frames(6)
	demo=current_scene
	p=demo.player
	city=demo.districts
	pad=demo.get_node("TouchControls")
	hud=pad.overlay
	book=hud.book
	if OS.get_cmdline_user_args().has("--legacy"):
		assert(demo.world.progress.legacy_proof=="PR92" and demo.mission.stage==1)
		assert(hud.book.record(0).is_empty())
		print("LEGACY loaded original sector")
	await tap(pad.ACTIONS.PAUSE*hud.size)
	assert(paused)
	var initial := [hud.mirror,hud.scale_id,hud.sense,hud.alpha_id]
	for key in ["LEFT","SIZE","SENSE","ALPHA"]: await button(key)
	assert(hud.mirror!=initial[0] and hud.scale_id!=initial[1] and hud.sense!=initial[2] and hud.alpha_id!=initial[3])
	await button("CLOSE")
	assert(not paused)
	demo.mission._set_stage(3)
	p.position=Vector3(0,1,19)
	demo.mission._process(.016)
	demo.transit.toggle()
	demo.transit.choose(0)
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(9))
	await warp(Vector3(12015,1,17))
	var c=hud.chart
	await tap(pad.ACTIONS.ATLAS*hud.size)
	assert(paused and hud.sheet=="ATLAS")
	await button("IN")
	assert(hud.map_rect.has_area() and hud.safe.encloses(hud.map_rect))
	for key in hud.regions:
		assert(not hud.regions[key].intersects(hud.map_rect))
	var k:float=hud.map_ppm
	await tap(hud.map_start+Vector2(0,-17)*k)
	assert(c.pin.is_finite() and c.route.is_empty())
	await tap(hud.map_start+Vector2(0,-34)*k)
	print("CANAL ",c.eye," to ",c.pin," by ",c.route)
	assert(c.route.size()>=4)
	for i in range(1,c.route.size()):
		var a:Vector2=c.route[i-1]
		var b:Vector2=c.route[i]
		for j in 101:
			var q:=a.lerp(b,.01*j)
			if absf(q.y)<10.: assert(absf(q.x-12000.)<3.76)
			for w in c.blocks: assert(not w.grow(.38).has_point(q))
	var mark=c.pin
	await button("CLOSE")
	assert(city.travel(10))
	await warp(Vector3(16000,1,12))
	assert(not c.pin.is_finite() and not c.locks.is_empty())
	c.place_pin(demo,Vector2(16000,-31))
	hud.sync()
	assert(c.route.is_empty())
	await action("USE")
	hud.sync()
	print("SEAL ",c.route)
	assert(c.route.size()>=2 and city.night_city.progress==1)
	await warp(Vector3(16000,1,-31))
	await action("USE")
	assert(city.night_city.court==1)
	assert(city.travel(9))
	await warp(Vector3(12015,1,17))
	assert(c.pin==mark and c.route.size()>2)
	await tap(pad.ACTIONS.ATLAS*hud.size)
	await button("CLEAR")
	assert(not c.pin.is_finite())
	await button("CLOSE")
	demo.queue_free()
	await frames()
	print("PASS wet bank rejected, canal by bridge, locked/unlocked court, pins, clip, settings")
	quit()
