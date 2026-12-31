extends "res://tools/rendering_v4/route.gd"
## A silent viewport capture only: no substitution of cameras or backgrounds.
## --fixed-fps 30, record every two simulation frames (15 unique samples/s).
## Operates in the real Atlas flight and country touring controllers.
var written:=0
func record_frame(label:String):
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var image:=root.get_texture().get_image()
	assert(image and not image.is_empty())
	assert(image.save_jpg(arg("capture")+"/%s-%04d.jpg"%[label,written],.94)==OK)
	if written%30==0: print("MOTION ",label," ",written," camera=",cam.global_position)
	written+=1

func flight():
	game=load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.ui.toggle("")
	game.music.stop()
	game.music.stream=null
	game.ui.hide()
	game.day=false
	game.weather=2
	game.atmosphere()
	game.hero.position=Vector3(25.,46.,102.)
	game.yaw=.27
	game.pitch=-.21
	game.camera_ready=false
	cam=game.cam
	attach()
	director.present(17.7,"breakthrough",true)
	await wait(3)
	key(KEY_V,true)
	key(KEY_V,false)
	key(KEY_SPACE,true)
	await wait(2)
	assert(game.flying)
	var highest:float=cam.global_position.y
	for i in 144:
		if i==64:
			key(KEY_SPACE,false)
			key(KEY_W,true)
		if i==78:
			key(KEY_W,false)
			key(KEY_Z,true)
		await wait(2)
		highest=maxf(highest,cam.global_position.y)
		if selected(i,20):record_frame("flight")
	key(KEY_Z,false)
	print("FLIGHT_FILM frames=",written," high=",highest," end=",cam.global_position)
	assert(highest>120. and cam.global_position.y<82.)

func drive(repeat_run:=false):
	if repeat_run: return
	assert(city.travel(0))
	var p=game.player
	var world=city.country
	game.get_node("Weather").set_weather(2)
	director.present(18.5,"blizzard",true)
	p.position=Vector3(-1998,1,6033)
	p.rotation.y=PI
	await wait(20)
	assert(world.call_car() and p.interact_aimed() and world.driving())
	var car=world.tour.car
	var start:float=world.tour.metres
	p.toggle_view()
	assert(car.cockpit)
	cam=world.tour.camera
	assert(cam==root.get_camera_3d())
	var touch=game.get_node("TouchControls")
	var stick:=InputEventScreenTouch.new()
	stick.index=4
	stick.pressed=true
	stick.position=touch.overlay.stick_pos-Vector2(0,touch.stick_radius(touch.overlay.size)*.99)
	assert(touch.handle_touch(stick))
	for i in 105:
		await wait(2)
		if selected(i,60):record_frame("drive")
	touch.reset_touches()
	print("DRIVE_FILM frames=",written," metres=",world.tour.metres-start," end=",world.tour.position)
	assert(world.tour.metres-start>22. and car.velocity>0.)

func selected(i:int,start:int)->bool:
	if args.has("--still"):return i==start
	return not args.has("--short") or i in range(start,start+24)
