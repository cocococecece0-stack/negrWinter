extends "res://tools/animation_v2/wave9_slot4_cast.gd"
## Production walkers. Artificial distance fixture; no navigation, renderer
## or rig tick runs implicitly. Timings include pose() and _process().
var strict:=false

func fill():
	for j in 2:
		for role in Looks.GROUPS:
			for index in 3:
				var a:=Walker.new()
				a.mobile=true
				a.setup(Color("817362"),index+j*3,role)
				root.add_child(a)
				a.set_process(false)
				a.cast_due=100.
				actors.append(a)

func exercise(tier:String,metres:float,stationary:bool):
	var start:=Time.get_ticks_usec()
	for i in actors.size():
		var a=actors[i]
		a.position=Vector3(float(i%6-3)*.31,0,-metres)
		a._lod(tier,tier=="mobile_far")
		a.rotation.y=PI
		a.previous=PI
	inventory(tier,start)
	var speed:=0. if stationary else 1.6
	var samples:=PackedInt64Array()
	var dt:=1./hz
	var ticks:=0
	var updates:=0
	var seconds:=30 if OS.get_cmdline_user_args().has("--long11") else 6
	for frame in hz*(seconds+1):
		if frame==hz:
			for a in actors:updates-=a.pose_updates
		var stamp:=Time.get_ticks_usec()
		for a in actors:
			a.pose(a.stride+speed*dt,speed)
			a._process(dt)
		if frame>=hz:samples.append(Time.get_ticks_usec()-stamp)
	for a in actors:
		assert(a.current_lod==tier and not a.is_processing())
		ticks+=a.pose_updates
	updates+=ticks
	assert(updates>0 and (updates==samples.size()*24 if metres<6. else updates<=samples.size()*6))
	samples.sort()
	print("CAST11 hz=",hz," tier=",tier," speed=",speed," actors=24 frames=",samples.size()," updates=",updates," us50_95_99=",samples[samples.size()/2],"/",samples[floori(samples.size()*.95)],"/",samples[floori(samples.size()*.99)])

func observe(camera:Camera3D):
	# Actual 24 walkers, facing -Z. Load at the same point, then let
	# process frames advance so the normal mobile admission limit applies.
	var near:=0
	var worst:=0
	var frames:=0
	camera.position=Vector3(.92,1.58,-1.75)
	camera.rotation.y=PI
	for a in actors:
		a.position=Vector3.ZERO
		a.rotation=Vector3.ZERO
		a.previous=0.
		a.lag=0.
		a.speaking=true
		a.pose(a.stride,0.)
		a._lod("mobile_far",true)
	for frame in 32:
		var count:=0
		for a in actors:
			a._process(1./hz)
			if a.current_lod=="mobile" and not a.dormant:count+=1
		frames+=1
		worst=maxi(worst,count-near)
		near=count
		if near==actors.size():break
		await process_frame
	assert(near==actors.size() and worst<=2)
	var actor=actors[0]
	for frame in hz:actor._process(1./hz)
	print("ADMISSION11 frames=",frames," max=",worst," visible=",near," look=",actor.looking," follow=",actor.response_v2.yaw)
	if strict:
		assert(actor.engaged and actor.looking<-.2)
		assert(absf(actor.response_v2.yaw)<.17 and actor.response_v2.state in ["nod","explain"])

func edge():
	var maximum:=0.
	var pelvis:=0.
	for a in actors:
		var skeleton=a.rig
		for next in ["mobile","mobile_far","mobile"]:
			var before:={}
			for i in a.joints:
				if i>=0:before[skeleton.get_bone_name(i)]=skeleton.get_bone_pose_rotation(i)
			var hip:Vector3=skeleton.get_bone_pose_position(a.joints[0])
			a._lod(next,next=="mobile_far")
			assert(a.rig==skeleton and a.find_children("*","Skeleton3D",true,false).size()==1)
			for bone in before:
				var j:int=skeleton.find_bone(bone)
				if j>=0:
					var q:Quaternion=skeleton.get_bone_pose_rotation(j)
					assert(q.is_normalized())
					maximum=maxf(maximum,rad_to_deg(q.angle_to(before[bone])))
			pelvis=maxf(pelvis,hip.distance_to(skeleton.get_bone_pose_position(a.joints[0])))
			a._apply(1./hz)
	print("REBIND11 max_deg=",maximum," max_hip_m=",pelvis)
	if strict:assert(maximum<.2 and pelvis<.001)

func release_all():
	var refs:=[]
	for a in actors:
		refs.append(weakref(a.rig))
		refs.append(weakref(a.cast_source))
		a.free()
	actors.clear()
	for ref in refs:assert(ref.get_ref()==null)
	for key in Looks.bank:assert(Looks.bank[key].get_ref()==null)
	print("RESET11 freed=",refs.size()," static=",OS.get_static_memory_usage()," objects=",Performance.get_monitor(Performance.OBJECT_COUNT))

func run():
	seed(401170)
	strict=OS.get_cmdline_user_args().has("--qualify11")
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3.UP
	camera.make_current()
	for repeat in 3:
		fill()
		if repeat==0:
			exercise("mobile",3.,false)
			exercise("mobile_far",38.,false)
			edge()
			exercise("mobile_far",38.,true)
			await observe(camera)
		else:
			for a in actors:
				a._lod("mobile")
				a._apply(1./hz)
		release_all()
		await process_frame
	camera.free()
	print("WAVE11_CROWD_PASS hz=",hz)
	quit()
