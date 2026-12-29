extends "res://tools/playability/cases.gd"
var counter:=0
func record():
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_jpg(OS.get_environment("FRAMES").path_join("%05d.jpg"%counter),.9)==OK)
	counter+=1
func orbit(name_:String,n:int):
	print("RECORD ",name_)
	hud.open("ATLAS")
	for i in 4: await RenderingServer.frame_post_draw
	for i in n:
		var t:=float(i)/maxf(1.,n-1.)
		hud.atlas.board.yaw=lerpf(-.32,.8,t)
		hud.atlas.board.pitch=lerpf(65.,48.,t)
		hud.map_range=lerpf(104.,245.,smoothstep(0.,1.,t))
		hud.queue_redraw()
		await record()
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
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(8))
	await frames(6)
	await orbit("aurelia",90)
	assert(city.travel(9))
	await warp(Vector3(12015,1,17))
	await orbit("xinhai",90)
	demo.queue_free()
	await frames()
	print("RECORDED ",counter)
	quit()
