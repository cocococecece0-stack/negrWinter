extends "res://tools/flight/pilot.gd"
const Controller=preload("res://native/flight/controller.gd")

# Repeatable wind bench alongside, never in place of, the real route.
func wind_trial(rate:int,weather:Vector3)->Vector3:
	var control:=Controller.new()
	var velocity:=Vector3(0,0,-14)
	var p:=Vector3(0,100,0)
	control.deploy(0.,velocity,false)
	control.wind=weather
	for i in 6*rate:
		control.agl=p.y
		velocity=control.step(1./rate,velocity,Vector2.ZERO,0.,false,false,false,250.)
		p+=velocity/rate
	return p

func wind_bench():
	for air_speed in [Vector3.ZERO,Vector3(10,0,0),Vector3(0,0,10),Vector3(0,0,-10)]:
		var a:=wind_trial(30,air_speed)
		var b:=wind_trial(60,air_speed)
		print("WIND ",air_speed," 30=",a," 60=",b)
		check(a.distance_to(b)<.28,"relative wind")
		if air_speed.x>0:check(a.x>50.,"drift")
		if air_speed.z!=0:check(a.z*signf(air_speed.z)>wind_trial(30,Vector3.ZERO).z*signf(air_speed.z),"wind direction")

func rewind():
	var world=game.world
	var id:String=game.mission.POWER_ID
	var old:Dictionary=world.states[id].duplicate(true)
	var off:=old.duplicate(true)
	off.active=not off.get("active",true)
	for sector in [false,true]:
		check(world.set_object_state(id,off),"change circuit")
		check(world.rewind_sector() if sector else world.rewind_object(id),"rewind")
		await hold(.22)
		check(world.states[id]==old and air() and motion.last_capture.camera_owner=="flight" and motion.body.wings.visible and motion.motion.opening>.99,"resume rewind")
	print("REWIND local+sector ",id," restored=",old==world.states[id])

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	wind_bench()
	await prepare()
	var render=game.get_node("RenderV4")
	var base_nodes:=0
	var min_ram:=0
	for i in 5:
		var weather:String=["clear","snow","blizzard","rain","clear"][i]
		render.present(14.,weather,true)
		await frames(8)
		check(render.last_weather==weather,"front "+weather)
		if i==0:
			key(KEY_W,true)
			await frames(9)
			key(KEY_SPACE,true)
			await frames(4)
			key(KEY_SPACE,false)
			key(KEY_W,false)
		before=at()
		if i%2==1:
			key(KEY_V,true)
			key(KEY_V,false)
		else:launch()
		check(air(),"lift "+str(i))
		key(KEY_SPACE,true)
		await hold(1.85)
		key(KEY_SPACE,false)
		check(air() and f.agl>4. and motion.body.sails.vanes.size()==2,"altitude and membranes")
		if i==0 and scene_id>=0:await rewind()
		if i==2:
			check(motion.borrow_camera("lookout"),"camera loan")
			await hold(.2)
			motion.release_camera("lookout")
			await hold(.1)
			check(motion.motion.opening>.99 and motion.last_capture.camera_owner=="flight","return view")
		if i==1:
			key(KEY_V,true)
			key(KEY_V,false)
			await frames(4)
			check(not air(),"fold")
			key(KEY_V,true)
			key(KEY_V,false)
			check(air(),"reopen")
			before=at()
		key(KEY_D,true)
		await hold(.85)
		key(KEY_D,false)
		key(KEY_S,true)
		await hold(.68)
		key(KEY_S,false)
		check("brake" in phases,"brake")
		await land()
		await frames(hz)
		if i==0:
			base_nodes=get_node_count()
			min_ram=OS.get_static_memory_usage()
		print("CYCLE ",i+1," weather=",render.last_weather," wind=",f.wind," landed=",at()," nodes=",get_node_count()," static=",OS.get_static_memory_usage())
		check(not air() and motion.motion.opening<.01 and not motion.body.sails.tail.visible,"folded")
		if scene_id<0:check(get_node_count()<=base_nodes+18,"no duplicate rig")
	print("DELTA nodes=",get_node_count()-base_nodes," static=",OS.get_static_memory_usage()-min_ram)
	await finish()
