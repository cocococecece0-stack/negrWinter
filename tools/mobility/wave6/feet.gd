extends SceneTree
## Re-evaluate the production IK against actual trim and rotating wheel
## triangles. This is a chassis-space clearance probe, not a skin collision test.
func _initialize():call_deferred("run")

func run():
	assert("--disposable" in OS.get_cmdline_user_args())
	root.disable_3d=true
	var game=load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	game.music.stop()
	var car=game.car
	var motion=game.get_node("MotionV2")
	var solver=motion.driver
	var pose:=[]
	pose.resize(14)
	var contacts:=0
	var samples:=0
	for index in car.Catalog.Fleet.size():
		car.Catalog.mount(car,index)
		car.occupied=true
		var trim:TriangleMesh=car.coach.parts.Trim.generate_triangle_mesh()
		var rim:TriangleMesh=car.coach.parts.Steer.generate_triangle_mesh()
		var peak:=0.
		var hits:=0
		for state in 3:
			var dt:=1./60.
			for tick in 18:
				game.drive(dt,Vector3.FORWARD if state==1 else Vector3.ZERO,state==2,false)
				solver.apply(car,pose,1.,dt)
				solver.seated(car,pose)
				peak=maxf(peak,solver.boot_error)
				for leg in [3,6]:
					var hip:Vector3=pose[13]+solver.Legs.Rig.ANCHORS[leg]-solver.Legs.Rig.ANCHORS[0]
					var knee:Vector3=hip+pose[leg]*solver.Legs.THIGH
					var ankle:Vector3=solver.Legs.ankle(pose,leg)
					var toe:Vector3=ankle+pose[leg]*pose[leg+1]*pose[leg+2]*solver.TOE
					var wheel:Transform3D=car.column.transform.affine_inverse()
					if trim.intersect_segment(knee,ankle) or trim.intersect_segment(ankle,toe) or trim.intersect_segment(hip.lerp(knee,.5),knee) or rim.intersect_segment(wheel*hip,wheel*knee) or rim.intersect_segment(wheel*knee,wheel*ankle):hits+=1
					samples+=1
		print("FOOT ",car.spec.key," peak_m=",peak," hits=",hits)
		assert(peak<.002)
		contacts+=hits
	game.free()
	await process_frame
	print("FOOT_RESULT contacts=",contacts," samples=",samples)
	quit(int(contacts!=0))
