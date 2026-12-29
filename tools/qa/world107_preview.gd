extends "res://tools/playability/cases.gd"
const G=preload("res://native/country/geo.gd")
var cam:Camera3D
func shot(name:String):
	for i in 4: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_jpg(OS.get_environment("QA_DIR").path_join(name+".jpg"),.96)==OK)
	print("WORLD_CAPTURE ",name," ",img.get_size())
func view(name:String,at:Vector3,eye:Vector3,look:Vector3):
	var w=city.country
	p.position=at-G.SHIFT[w.frame]
	p.velocity=Vector3.ZERO
	for i in 18: await physics_frame
	for i in 22: await process_frame
	var shift:Vector3=G.SHIFT[w.frame]
	cam.global_position=eye-shift
	cam.look_at(look-shift,Vector3.UP)
	cam.make_current()
	await shot(name)
	print("LOCATION ",name," frame ",w.frame," cells ",w.cells.size()," origin ",w.current())
	p.camera.make_current()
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
	await shot("01-world-atlas")
	hud.atlas.board.yaw=.30
	hud.atlas.board.pitch=53.
	hud.queue_redraw()
	await shot("02-world-atlas-angle")
	hud.close()
	await frames(6)
	cam=Camera3D.new()
	cam.far=1500.
	cam.fov=64.
	demo.add_child(cam)
	await view("03-village",Vector3(-1234,-5,6232),Vector3(-1258,6,6208),Vector3(-1210,-1,6250))
	await view("04-lighthouse",Vector3(1054,-22,8180),Vector3(1017,-5,8135),Vector3(1059,-4,8180))
	await view("05-radar",Vector3(5988,219,4090),Vector3(5943,235,4054),Vector3(5990,232,4090))
	await view("06-delta",Vector3(180,-30,7160),Vector3(150,-10,7120),Vector3(180,-25,7180))
	await view("07-canyon",Vector3(5730,8,2620),Vector3(5720,32,2580),Vector3(5840,21,2730))
	var pt:Vector3=G.tracks[0][G.tracks[0].size()/2]
	await view("08-bridge",pt+Vector3.UP,pt+Vector3(-20,12,-27),pt+Vector3(0,0,100))
	demo.queue_free()
	await frames()
	quit()
