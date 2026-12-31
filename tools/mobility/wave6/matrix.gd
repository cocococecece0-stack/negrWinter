extends SceneTree
## Actual Atlas controller, camera and hinges. Place a stationary car and
## approach on each side. The winter contact values are test inputs here;
## contacts.gd and wave5/motor.gd separately exercise the production resolver.
func _initialize():call_deferred("run")
var failed:=0

func check(condition:bool,label:String):
	if not condition:
		failed+=1
		printerr("FAIL ",label)

func fixtures(c,game):
	var shell=c.coach
	var phone=shell.cabin.cradle
	if c.spec.key not in ["pacific","saloon"]:
		check(not phone,c.spec.key+" donor")
		return
	check(phone and phone.visible,c.spec.key+" clamp")
	var trim:TriangleMesh=shell.parts.Trim.generate_triangle_mesh()
	var eye:Vector3=c.spec.eye
	var cradle:TriangleMesh=phone.mesh.generate_triangle_mesh()
	var lowest:=0.
	var occluded:=0
	for x in [-.064,0.,.064]:
		for y in [-.027,0.,.027]:
			var at:Vector3=phone.transform*Vector3(x,y,.007)
			var screen:Vector2=game.cam.unproject_position(c.to_global(at))/root.get_visible_rect().size
			if trim.intersect_segment(eye,at) or not Rect2(0.,0.,1.,1.).has_point(screen):occluded+=1
			lowest=maxf(lowest,screen.y)
			check(screen.y>.55,c.spec.key+" horizon")
	for x in [-.066,.011,.046,.081]:
		var target:Vector3=phone.to_local(shell.instrument.to_global(Vector3(x,0,.019)))
		check(cradle.intersect_segment(phone.to_local(game.cam.position),target).is_empty(),"gauge")
	print("CRADLE ",c.spec.key," bottom=",lowest," missed=",occluded)
	check(occluded==0,c.spec.key+" phone samples")

func run():
	assert("--disposable" in OS.get_cmdline_user_args() and not FileAccess.file_exists("user://tide.cfg"))
	var hz:=60 if "--hz=60" in OS.get_cmdline_user_args() else 30
	Engine.physics_ticks_per_second=hz
	var dt:=1./hz
	root.disable_3d=true
	var g=load("res://native/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.toggle("")
	g.music.stop()
	# Dummy display starts at a square size even with --resolution.
	root.size=Vector2i(2436,1125) if hz==30 else Vector2i(1280,720)
	print("MATRIX viewport=",root.get_visible_rect()," root=",root.size)
	var c=g.car
	var count:=0
	var sides:=[0,0]
	for spec in c.Catalog.Fleet:
		for road in 4:
			for day in [true,false]:
				var side:=-1 if day else 1
				for lane in 2:
					c.convoy.along[lane]=[75.,205.][lane]
					c.convoy.speed[lane]=0.
					c.convoy.frames[lane]=c.convoy.sample(c.convoy.along[lane])
				c.park()
				c.Catalog.mount(c,c.Catalog.lookup(spec.key))
				c.position=Vector3(3.5,-.007,23.)
				c.heading=0.
				c.handling.pose(c)
				g.day=day
				g.weather=[1,0,2,1][road]
				g.atmosphere()
				c.surface=0 if road==1 else road
				g.hero.position=c.to_global(Vector3(2.35*side,0,spec.seat.z-.064))
				g.command(KEY_E)
				assert(c.occupied and c.swinging==side)
				var angle:=0.
				for i in hz+4:
					g.move(dt)
					angle=maxf(angle,absf(c.leaves[side].rotation.y))
				assert(angle>.92 and not c.swinging)
				sides[int(day)]+=1
				if not c.cockpit:g.command(KEY_C)
				for i in hz:
					g.drive(dt,Vector3(.12,0,-1.),false,false)
				var label:String="%s road=%d day=%s"%[spec.key,road,day]
				var state:Dictionary=c.status()
				check(c.road_contact==road and state.motor_on and state.speed_mps>1.,label+" motion")
				check(g.cam.position.distance_to(c.to_global(spec.eye))<.003,label+" camera")
				if c.coach.cockpit_finish:
					check(is_equal_approx(g.cam.fov,62. if spec.key=="saloon" else 60.),label+" fov")
					check(roundi(c.coach.cockpit_finish.get_shader_parameter("kmh"))==roundi(absf(c.velocity)*3.6),label+" km/h")
				if road==0 and day:fixtures(c,g)
				if road==1:check(c.coach.film>.9 and not c.coach.covered,label+" rain")
				if road==2:check(c.coach.frost>.1 and c.sweep>0.,label+" frost")
				var before:Vector3=c.position
				for i in hz*4:
					g.drive(dt,Vector3.ZERO,true,false)
					if c.velocity==0.:break
				check(c.velocity==0. and state.speed_mps>0.,label+" stop")
				print("RUN ",hz," ",label," mps=",state.speed_mps," stop_m=",before.distance_to(c.position)," eye=",state.cabin.eye_m)
				check(c.access(side,g.hero,false),label+" exit")
				for i in hz+5:g.move(dt)
				check(g.hero.visible and not c.occupied and not c.swinging,label+" on foot")
				if road>=2:check(c.registry.current.salt>0.,label+" salt")
				check(c.workshop("wash") and c.coach.screen.get_shader_parameter("deposits")==Vector2.ZERO,label+" wash")
				count+=1
	g.free()
	for i in 6:await process_frame
	OS.delay_msec(200)
	print("MATRIX_RESULT hz=",hz," count=",count," entry_sides=",sides," failed=",failed)
	quit(int(failed!=0 or count!=64))
