extends "res://tools/playability/cases.gd"
const G=preload("res://native/country/geo.gd")
func shot(name:String):
	for i in 3: await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_jpg(OS.get_environment("QA_DIR").path_join(name+".jpg"),.95)==OK)
	print("ATLAS_CAPTURE ",name," ",image.get_size())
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
	await frames(8)
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	G.prepare()
	hud.open("ATLAS")
	hud.atlas.fit(hud)
	hud.queue_redraw()
	await shot("01-full-world")
	hud.atlas.board.yaw=.25
	hud.atlas.board.pitch=55.
	hud.queue_redraw()
	await shot("02-oblique-world")
	for f in 4:
		hud.atlas.city=f
		hud.atlas.overview(hud)
		hud.queue_redraw()
		await shot("03-city-%d"%f)
	hud.atlas.fit(hud)
	hud.queue_redraw()
	await frames(4)
	for i in 75:
		var t:=float(i)/74.
		hud.atlas.board.yaw=lerpf(-.20,.40,t)
		hud.atlas.board.pitch=lerpf(40.,57.,t)
		hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		assert(image.save_jpg(OS.get_environment("QA_DIR").path_join("frame-%04d.jpg"%i),.91)==OK)
		if i%15==0: print("ATLAS_FRAME ",i)
	hud.close()
	demo.queue_free()
	await frames()
	quit()
