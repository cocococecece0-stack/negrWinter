extends SceneTree
## Metre-scale IK fixture for the shipped NPCs. The player and dialogue
## routes run separately in wave11_field and human_v3/qa/encounters.
const Walker=preload("res://native/aurelia_walker.gd")
const Looks=preload("res://native/actors/looks.gd")

func _initialize():
	call_deferred("run")

func run():
	var floor_body:=StaticBody3D.new()
	var plane:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(6.,.2,28.)
	plane.shape=shape
	floor_body.add_child(plane)
	floor_body.position=Vector3(0,-.1,-5)
	root.add_child(floor_body)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await physics_frame
	await physics_frame
	for hz:int in [30,60]:
		Engine.physics_ticks_per_second=hz
		var dt:=1./hz
		for role in Looks.GROUPS:
			var index:=0 if role=="Winter" else 2
			var actor:=Walker.new()
			actor.mobile=true
			actor.setup(Color("817362"),index,role)
			root.add_child(actor)
			actor.set_process(false)
			actor._lod("mobile")
			actor.cast_due=100.
			var steps:=[]
			var drops:=[]
			var worst:=0.
			var previous:=[Vector3.INF,Vector3.INF]
			for t in 5*hz:
				actor.position.z-=dt*1.56
				camera.position=actor.position+Vector3(0,1.,3.)
				actor.pose(actor.stride+1.56*dt,1.56)
				actor._process(dt)
				for i in 2:
					var phase:=fposmod(actor.cycle+.5*i,1.)
					var boot:=actor.rig.get_bone_global_pose(actor.joints[5+3*i])
					var ankle:=actor.rig.to_global(boot.origin)
					if t>hz and phase>.132 and phase<.31:
						assert(actor.feet.valid[i] and actor.feet.locked[i])
						if previous[i].is_finite():
							steps.append((ankle-previous[i]).slide(Vector3.UP).length())
						previous[i]=ankle
						drops.append(absf(ankle.y-.108*actor.scale.y))
					else:previous[i]=Vector3.INF
			steps.sort()
			drops.sort()
			assert(steps.size()>hz/2 and actor.feet.probes<=304)
			var probe_count:=actor.feet.probes
			for t in hz:
				actor.rotate_y(.36*dt)
				actor.pose(actor.stride,0.)
				actor._process(dt)
				worst=maxf(worst,actor.feet.turn_mix)
			print("CONTACT11 ",actor.get_meta("look_id")," hz=",hz," pairs=",steps.size()," slide95_max=",steps[int(steps.size()*.95)],"/",steps.back()," height95_max=",drops[int(drops.size()*.95)],"/",drops.back()," turn=",worst," rays=",probe_count)
			if OS.get_cmdline_user_args().has("--qualify11"):
				assert(worst>.95 and steps.back()<.002 and drops.back()<.012)
			actor.free()
	camera.free()
	floor_body.free()
	print("FOOTFALL11_PASS")
	quit()
