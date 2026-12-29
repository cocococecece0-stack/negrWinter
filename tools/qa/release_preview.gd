extends "res://tools/playability/cases.gd"
func shot(name:String):
	for i in 6: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_jpg(OS.get_environment("QA_DIR").path_join(name+".jpg"),.96)==OK)
	print("ATLAS_CAPTURE ",name," ",img.get_size())
func atlas_shots(name:String):
	hud.open("ATLAS")
	await shot(name+"-local")
	hud.atlas.overview(hud)
	hud.atlas.board.pitch=55.
	hud.queue_redraw()
	await shot(name+"-overview")
	hud.close()
	await frames(3)
func run():
	assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
	await frames(6)
	demo=current_scene
	p=demo.player
	city=demo.districts
	pad=demo.get_node("TouchControls")
	hud=pad.overlay
	book=hud.book
	demo.mission._set_stage(3)
	p.position=Vector3(0,1,19)
	demo.mission._process(.016)
	demo.transit.toggle()
	demo.transit.choose(0)
	await frames(6)
	await atlas_shots("01-morozov")
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(8))
	await frames(6)
	await atlas_shots("02-aurelia")
	assert(city.travel(9))
	await warp(Vector3(12015,1,17))
	hud.open("ATLAS")
	hud.chart.place_pin(demo,Vector2(12015,-17))
	hud.sync()
	await shot("03-xinhai-gps")
	hud.atlas.overview(hud)
	hud.atlas.board.pitch=55.
	hud.queue_redraw()
	await shot("03-xinhai-overview")
	hud.close()
	assert(city.travel(10))
	await warp(Vector3(16000,1,12))
	await atlas_shots("04-noctis")
	demo.queue_free()
	await frames()
	quit()
