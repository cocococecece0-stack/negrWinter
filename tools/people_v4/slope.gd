extends SceneTree
const Walker = preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("_run")
func _run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.4,3)
	var body:=StaticBody3D.new()
	root.add_child(body)
	var shape:=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(5.,.1,5.)
	shape.position.y=-.05
	body.add_child(shape)
	body.rotation.x=.23
	var actor:=Walker.new()
	root.add_child(actor)
	actor.setup(Color.WHITE,1,"Office")
	actor.set_process(false)
	for fps in [30,60]:
		for yaw in [0.,PI/2.,PI]:
			actor.rotation.y=yaw
			actor.previous=INF
			actor.feet.reset()
			await physics_frame
			for frame in fps: actor._process(1./fps)
			for joint in [5,8]:
				var boot := actor.rig.get_bone_global_pose(actor.joints[joint])
				var normal := actor.rig.global_basis*boot.basis*(actor.basis_to_clip.inverse()*Vector3.UP)
				var err:=rad_to_deg(normal.angle_to(body.global_basis.y))
				print(fps," yaw ",yaw," sole error deg ",err)
				assert(err<1.5)
	print("PASS both feet on a 13 degree ramp, across, uphill and downhill")
	quit()
