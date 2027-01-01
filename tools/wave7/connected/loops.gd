extends "res://tools/wave7/connected/closet.gd"
## Paused gameplay menus with real viewport dispatch. Cancellation, immediate
## same-ID reuse, window focus, back key, busy slot, car boarding and return.
func touch(id:int,pos:Vector2,down:bool,cancel:=false):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.pressed=down
	e.position=pos
	e.canceled=cancel
	root.push_input(e,true)

func drag(id:int,pos:Vector2,amount:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=pos+amount
	e.relative=amount
	root.push_input(e,true)

func esc():
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_ESCAPE
		e.pressed=down
		root.push_input(e,true)
	await frames(4)
	assert(not paused and not hub.visible and not motion.borrowed)

func run():
	await boot(false)
	var car=scene.car
	scene.hero.position=car.to_global(Vector3(0,0,4.5))
	await frames(5)
	var cam:=root.get_camera_3d()
	var id:int=car.get_instance_id()
	var car_count:int=scene.find_children("*","Camera3D",true,false).size()
	var initial:String=motion.body.outfit
	var old=Ap.read(w)
	for i in 10:
		root.size=Vector2i(2436,1125) if i%2 else Vector2i(960,444)
		hub.open("wardrobe")
		await frames(3)
		var page=hub.surface
		assert(page.leased)
		layout()
		var center:Vector2=page.inspect_rect.get_center()
		touch(4,center,true)
		touch(5,center+Vector2(60,0),true)
		var distance:float=page.distance
		drag(5,center+Vector2(60,0),Vector2(24,0))
		assert(page.orbit_fingers.size()==2 and page.distance<distance)
		touch(4,center,false,true)
		hub.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		assert(page.orbit_fingers.is_empty() and page.fingers.is_empty())
		await tap("card/1")
		assert(page.fitting)
		var button:Vector2=page.items.wear.get_global_rect().get_center()
		touch(4,button,true)
		touch(4,button,false,true)
		assert(page.fitting and Ap.read(w)==old)
		if i==0:
			w.begin_batch()
			await tap("wear")
			w.end_batch()
			assert(not page.fitting and Ap.read(w)==old and motion.body.outfit==initial)
		await esc()
		assert(cam==root.get_camera_3d() and motion.body.outfit==initial)
		hub.open("garage")
		await frames(3)
		page=hub.surface
		layout()
		await tap("tune/paint/amber")
		assert(page.dirty())
		if i%2:
			await tap("revert")
			await tap("car/2")
			assert(page.stand)
			await tap("inside")
			assert(page.interior)
		await esc()
		assert(cam==root.get_camera_3d() and car.get_instance_id()==id and car.coach.visible)
		assert(Ap.read(w)==old and car.coach.get_meta("appearance").paint=="factory")
		assert(scene.find_children("*","Camera3D",true,false).size()==car_count)
		assert(scene.find_children("EquipmentView*","Camera3D",true,false).is_empty())
	# Enter the Pacific through the garage, not a synthetic occupied flag.
	scene.hero.position=car.to_global(Vector3(-2.35,0,car.spec.seat.z-.064))
	await frames(3)
	hub.open("garage")
	await frames(3)
	await tap("drive")
	await frames(88)
	assert(not hub.visible and car.occupied and not car.swinging)
	if not car.cockpit:scene.command(KEY_C)
	await frames(52)
	assert(car.cockpit and car.to_local(root.get_camera_3d().global_position).distance_to(car.spec.eye)<.03)
	scene.command(KEY_C)
	await frames(40)
	assert(not car.cockpit)
	scene.command(KEY_E)
	await frames(88)
	assert(not car.occupied and not car.swinging)
	unload_current_scene()
	await frames(12)
	print("LOOPS_PASS cycles=10 busy=denied camera_restored=true drive_enter_exit=true")
	quit()
