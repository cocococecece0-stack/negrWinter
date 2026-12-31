extends SceneTree
## Same live Walker rig and scheduler as the street. Measures the complete callback.
const Walker=preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("run")
func run():
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.position=Vector3(0,1.56,0)
	var cast:=[]
	var labels:={}
	var hz:=30 if OS.get_cmdline_user_args().has("--rate=30") else 60
	var baseline:=OS.get_cmdline_user_args().has("--baseline")
	var dt:=1./hz
	for count:int in [1,6,12]:
		while cast.size()<count:
			var walker:=Walker.new()
			walker.setup(Color.WHITE,cast.size(),"Winter")
			root.add_child(walker)
			walker.set_process(false)
			walker.position=Vector3((cast.size()%4)*1.2,0,-2.-floori(cast.size()/4.)*1.6)
			cast.append(walker)
		var times:=[]
		for i in hz*3:
			var start:=Time.get_ticks_usec()
			for walker in cast:
				walker.pose(float(i)*1.42*dt,1.42)
				walker._process(dt)
			times.append(Time.get_ticks_usec()-start)
		times.sort()
		print("ACTORS n=",count," hz=",hz," base=",baseline," total_us=",times[times.size()/2],"/",times[int(times.size()*.95)]," nodes=",get_node_count())
	for actor in cast:
		var at:Vector3=actor.position
		actor.pose(0.,0.)
		actor.acting.reversing=false
		actor.position.z=-37.
		actor._process(.29)
		assert(actor.current_lod=="mobile_far")
		actor.position=at
		actor._process(.28)
		assert(actor.current_lod!="mobile_far")
		if baseline: continue
		var reaction=actor.response_v2
		for n in 5:
			actor.clock=n*5.3
			actor._apply(dt)
			labels[reaction.state]=true
		actor.speaking=true
		actor._apply(dt)
		labels[reaction.state]=true
		actor.speaking=false
		actor.pose(1.,1.)
		actor._apply(dt)
		labels[reaction.state]=true
		actor.pose(1.,0.)
		actor.acting.hold=true
		actor._apply(dt)
		assert(reaction.state=="native")
		actor.acting.hold=false
		actor.position=Vector3(0,0,-1.7)
		actor._apply(dt)
		for j in hz:
			actor.position.z=minf(-.85,actor.position.z+3.2*dt)
			actor._apply(dt)
			labels[reaction.state]=true
	print("LOD=near/far/near states=",labels)
	if not baseline:
		for state in ["wait","cold","pockets","scan","walk","flinch","retreat","explain","nod"]: assert(labels.has(state),state)
	for actor in cast: actor.queue_free()
	cam.queue_free()
	for i in 4: await process_frame
	print("ACTORS_PASS exit_nodes=",get_node_count())
	quit()
