extends "res://tools/qa/wave11_sandbox/wave11_moments_entry.gd"
## Public transport transitions and one explicit approach per city. After
## approach, only ordinary joystick touches. No NPC/time/weather writes.
var screen:Vector2
var point_count:=0
var total_walk:=0.
var seconds:=0.
var voice_types:={}

func stick(pad,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=8
	e.position=pad.stick_center(screen)
	e.pressed=down
	assert(pad.handle_touch(e))

func sample_sounds(out:Dictionary):
	for v in field.find_children("*","AudioStreamPlayer3D",true,false):
		if not v.playing or v.stream==null:continue
		if v.global_position.distance_squared_to(p.global_position)>minf(45.,v.max_distance if v.max_distance>0. else 45.)**2:continue
		var clip:String=v.stream.resource_path.get_file()
		if not clip:clip=v.stream.get_class()
		out[clip]=true
		voice_types[clip]=true

func stroll(id:String,centre:Vector3,along:Vector3,length:float,facing:Vector3):
	await approach(centre)
	var pad=field.get_node("TouchControls")
	var budget:=hz*(16 if "--short" in OS.get_cmdline_user_args() else 154)
	var last:Vector3=p.position
	var edges:=0
	var travelled:=0.
	var stall:=0
	var worst:=0
	var near:=0
	var pool:=0
	var sounds:={}
	var sign_x:=1.
	var gesture:=InputEventScreenDrag.new()
	gesture.index=8
	var goal:=centre+along*length
	var wait_left:=0
	var held:=false
	var points:={}
	var crowd=contacts.crowd
	for n in budget:
		var at:Vector3=p.position
		var moved:=Vector2(at.x-last.x,at.z-last.z).length()
		if moved>.34:
			problem(id,"discontinuity "+str(moved))
			break
		last=at
		travelled+=moved
		if n%hz==0:
			p.camera.look_at(at+facing*3.+Vector3.UP*.31)
			var count:=0
			for actor in get_nodes_in_group("walking_resident"):
				if actor.is_visible_in_tree() and actor.global_position.distance_squared_to(at)<35.*35.:count+=1
			near=maxi(near,count)
			pool=maxi(pool,crowd.get_child_count()+int(is_instance_valid(crowd.patrons.actor)))
			for k in contacts.live:points[k]=true
			if n%(hz*3)==0:sample_sounds(sounds)
		var delta:=goal-at
		delta.y=0.
		if wait_left>0:
			wait_left-=1
		elif delta.length()<.25:
			edges+=1
			sign_x*=-1.
			goal=centre+along*length*sign_x
			wait_left=hz*(1+edges%3)
			if held:stick(pad,false)
			held=false
			stall=0
		else:
			if not held:stick(pad,true)
			held=true
			var axis:Vector3=p.global_basis.inverse()*delta.normalized()
			gesture.position=pad.stick_center(screen)+pad.stick_radius(screen)*Vector2(axis.x,axis.z)*.39
			assert(pad.handle_touch(gesture))
			stall=stall+1 if moved<.0001 else 0
			worst=maxi(worst,stall)
			if stall>hz*4:
				problem(id,"blocked heading to "+str(goal))
				break
		seconds+=1./hz
		await physics_frame
	if held:stick(pad,false)
	await ticks(4)
	if not pad.touches.is_empty() or not p.touch_move.is_zero_approx() or edges<1 or pool>3 or points.is_empty():problem(id,"touch/pool/coverage")
	print("W11_STREET ",id," ",JSON.stringify({"metres":travelled,"turns":edges,"pool_north_guests":pool,"near_group":near,"contacts":points.keys(),"stationary_command_s":float(worst)/hz,"voices_in_range":sounds.keys(),"camera":str(p.camera.global_transform),"fov":p.camera.fov,"clock":contacts.now}))
	total_walk+=travelled
	point_count+=points.size()

func run():
	if not await open_world():return
	screen=root.get_visible_rect().size
	assert(city.travel(0))
	await stroll("north",Vector3(-8.1,0,22.),Vector3.BACK,8.,Vector3.LEFT)
	assert(city.travel(8))
	city.chapter.visit(1)
	await stroll("plaza",Vector3(8379.,0.,12.4),Vector3.RIGHT,6.,Vector3.BACK)
	assert(city.travel(9))
	await stroll("canal",Vector3(11980.,0.,-297.35),Vector3.RIGHT,3.2,Vector3.BACK)
	assert(city.travel(10))
	await stroll("market",Vector3(16085.54,0.,86.),Vector3.BACK,3.1,Vector3.LEFT)
	assert(city.travel(0))
	await ticks(hz)
	if is_instance_valid(contacts.crowd.patrons.actor) or contacts.crowd.get_child_count()!=2:issues.append("retained guest")
	if not "--short" in OS.get_cmdline_user_args() and seconds<600.:issues.append("short run")
	print("W11_STROLL ",hz," seconds=",seconds," walked=",total_walk," contacts=",point_count," distinct_near_audio=",voice_types.size()," issues=",issues)
	if issues.is_empty():print("W11_STROLL_PASS ",hz)
	quit(int(not issues.is_empty()))
