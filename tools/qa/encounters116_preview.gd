extends "res://tools/life/encounters.gd"
var qa := OS.get_environment("QA_DIR")
func shot(filename: String):
	root.disable_3d=false
	for i in 4:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	var img := root.get_texture().get_image()
	assert(img.save_jpg(qa.path_join(filename+".jpg"),.95)==OK)
	print("CAPTURE ",filename," ",img.get_size()," at ",p.position," encounter ",director.active.id if director.active else "none")
	root.disable_3d=true

func place(zone:int, sub:int, at:Vector3, id:String):
	assert(city.travel(zone))
	if zone==8 and sub>=0: city.chapter.visit(sub)
	if zone==10 and sub>=0: city.night_city.visit(sub)
	await spawn(at)
	await ticks(13)
	assert(director.active and director.active.id==id)

func _run():
	assert(OS.get_cmdline_user_args().has("--life-test"))
	assert(RenderingServer.get_current_rendering_method()=="mobile")
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(5)
	world=demo.world
	director=p.life.encounters
	clock=p.life.climate.clock
	AudioServer.set_bus_mute(0,true)
	# Bakery open at actual authored clock phase. Approach through its existing door.
	await place(0,-1,Vector3(15,0,.66),"02")
	aim_at(Vector3(15,1.35,-.5))
	keyboard(KEY_E)
	await ticks(22)
	await go(Vector3(15,0,-1.76))
	await go(Vector3(12.93,0,-1.76))
	for i in 950: p.life.climate._process(.5)
	await ticks(10)
	await look("scale")
	await shot("01-bakery")
	await input_at("scale")
	await shot("02-bakery-conversation")
	# Last tram exterior and original ice-window interaction.
	await place(1,-1,Vector3(-1978.36,0,7.32),"01")
	aim_at(director.active.global_position+Vector3(0,1.3,0))
	await ticks(2)
	await shot("03-tram-approach")
	await go(Vector3(-1978.36,0,13.32))
	await go(Vector3(-1976,0,13.11))
	await look("glass")
	await shot("04-tram-inside")
	await input_at("glass")
	await input_at("glass",true)
	await shot("05-tram-echo")
	# The dogs and scarf at the actual heating main.
	await place(6,-1,Vector3(2019,0,4012.7),"04")
	var r=director.active
	aim_at(r.global_position+Vector3(0,.6,0))
	await ticks(25)
	await shot("06-heating-main")
	# Short actual time sequence at 10 frames per second; animate using engine physics.
	DirAccess.make_dir_recursive_absolute(qa.path_join("clip"))
	root.disable_3d=false
	for i in 30:
		await ticks(6)
		aim_at(r.global_position+Vector3(0,.65,0))
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		var img:=root.get_texture().get_image()
		assert(img.save_jpg(qa.path_join("clip/%04d.jpg"%i),.9)==OK)
	root.disable_3d=true
	# Canal encounter, then Noctis market.
	await place(9,-1,Vector3(12107,0,11.75),"20")
	await look("float")
	await shot("07-floating-kitchen")
	await place(10,0,Vector3(15985.71,0,78.53),"26")
	aim_at(director.active.global_position+Vector3(0,1.2,0))
	await ticks(5)
	await shot("08-night-market")
	print("CAPTURES complete; actual engine ",RenderingServer.get_video_adapter_name())
	quit()
