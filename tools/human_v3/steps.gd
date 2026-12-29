extends SceneTree
const Walker = preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("_run")
func block(at: Vector3, dims: Vector3) -> StaticBody3D:
	var floor_node := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = dims
	floor_node.position = at
	floor_node.add_child(shape)
	root.add_child(floor_node)
	return floor_node

func ankle(w: Walker, index: int) -> Vector3:
	return w.rig.to_global(w.rig.get_bone_global_pose(w.joints[index]).origin)

func _run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position=Vector3(0,1.4,2.7)
	var floor_node := block(Vector3(0,-.05,0),Vector3(8,.1,12))
	var ledge := block(Vector3(-.55,.08,0),Vector3(1.,.16,2.))
	var w := Walker.new()
	root.add_child(w)
	w.setup(Color.WHITE,0,"Winter")
	w.set_process(false)
	w.scale=Vector3.ONE
	await physics_frame
	await physics_frame
	for frame in 20: w._process(1./60.)
	var difference := ankle(w,5).y-ankle(w,8).y
	print("Stair 160 mm observed ",difference*1000.)
	assert(absf(difference-.16)<.014)
	ledge.position.x=4.
	await physics_frame
	await physics_frame
	for frame in 20: w._process(1./60.)
	assert(absf(ankle(w,5).y-ankle(w,8).y)<.01)
	for fps: int in [30,60]:
		w.feet.reset()
		w.cycle=0.
		w.stride=0.
		w.blend=1.
		var anchor := INF
		var worst := 0.
		var initial := w.feet.probes
		for frame in fps:
			var m := frame*1.306/fps
			w.position.z=-m
			w.pose(m,1.306)
			w._process(1./fps)
			if w.cycle>=.15 and w.cycle<=.31:
				if is_inf(anchor): anchor=ankle(w,5).z
				worst=maxf(worst,absf(ankle(w,5).z-anchor))
		print(fps," Hz slip mm ",worst*1000.," rays ",w.feet.probes-initial)
		assert(worst<.009 and w.feet.probes-initial<=62)
		assert(absf(w.cycle-(1.-1./fps))<.0001)
	var before := w.feet.probes
	w.position.z=-11.
	w._process(.2)
	assert(w.feet.probes==before and not w.feet.active)
	w.position.z=-1.
	w.pose(w.stride,0.)
	w.is_player=true
	w.airborne=true
	for k in 20: w._process(.0167)
	assert(w.acting.in_air and not w.feet.active)
	w.airborne=false
	for k in 30: w._process(.0167)
	assert(w.acting.landing>=.46 and w.feet.active)
	w.free()
	ledge.free()
	floor_node.free()
	print("PASS split elevation, stride, foot lock, distance gate and landing")
	quit()
