extends SceneTree
## The native runtime must use the downloaded movement clips, not only
## procedural state labels. These assertions compare source imports,
## Animation scalar keys, actual courier joints and deformed suit bones.
var failures: Array[String]=[]

func _initialize():
	call_deferred("run")

func check(ok: bool, name: String):
	if not ok:failures.append(name)

func keep_step(hero,dt:float,velocity:Vector3,grounded:=true,flying:=false,web:=false,climbing:=false):
	hero.animate(dt,velocity,flying,web,0.,grounded,climbing)

func sole_height(hero)->float:
	var low:=2.
	for leg in hero.legs:
		var foot: Node3D=leg[2]
		for p in [Vector3(0,-.105,-.19),Vector3(0,-.105,.075)]:
			low=minf(low,hero.to_local(foot.to_global(p)).y)
	return low

func imported_clip_count(path:String)->int:
	var pack:PackedScene=load(path)
	if pack==null:return -1
	var node:=pack.instantiate()
	var total:=0
	for p in node.find_children("*","AnimationPlayer",true,false):
		total+=p.get_animation_list().size()
	node.free()
	return total

func run():
	var motion=preload("res://native/courier_motion.gd")
	var lib:AnimationLibrary=motion.LIBRARY
	var manifest: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/manifest.json"))
	for pack in ["ual1","ual2"]:
		var path: String="res://assets/animations/"+pack+"_motion_source.glb"
		check(FileAccess.get_sha256(path)==manifest[pack]["selected_glb_sha256"],pack+" original motion subset SHA-256")
		check(imported_clip_count(path)==manifest[pack]["selected_clips"].size(),pack+" actual source clips import")
	check(FileAccess.get_sha256("res://assets/animations/courier_motion.tres")==manifest["retargeted_library_sha256"],"runtime library SHA-256")
	check(lib.get_animation_list().size()==8,"eight native Animation resources")
	for alias in lib.get_animation_list():
		var clip:=lib.get_animation(alias)
		check(clip.get_track_count()==14,alias+" all 13 joints and pelvis position")
		check(clip.track_get_key_count(3)>=20,alias+" sampled source track")
		var changed:=0.0
		for i in 13:
			var q:=clip.rotation_track_interpolate(i,clip.length*.11)
			var q2:=clip.rotation_track_interpolate(i,clip.length*.43)
			changed=maxf(changed,q.angle_to(q2))
		check(changed>.012,alias+" actual animated joints, not constant bind pose")
	var actor=preload("res://native/courier.gd").new()
	root.add_child(actor)
	var dt:=1./60.
	var thigh: Node3D=actor.legs[0][0]
	var initial:=thigh.quaternion
	for i in 120:keep_step(actor,dt,Vector3.ZERO)
	check(actor.motion.active_state==&"idle" and thigh.quaternion.angle_to(initial)>.004,"source idle breathing affects joint")
	for speed in [1.2,5.4,12.0]:
		var max_angle:=0.
		var floor_min:=10.
		var prev: Quaternion=thigh.quaternion
		for i in 120:
			keep_step(actor,dt,Vector3(0,0,-speed))
			if i>45:
				max_angle=maxf(max_angle,prev.angle_to(thigh.quaternion))
				floor_min=minf(floor_min,sole_height(actor))
		check(actor.motion.active_state==&"locomotion","locomotion at "+str(speed))
		check(max_angle>.22,"real cyclic thigh motion at "+str(speed))
		check(floor_min>-.025,"bounded boot-ground intersection at "+str(speed))
		print("animation speed ",speed," m/s; thigh excursion ",rad_to_deg(max_angle),"°, minimum sole ",floor_min)
	var thigh_bind:int=actor.rig.find_bone("ThighL")
	check(actor.rig.get_bone_pose_rotation(thigh_bind).angle_to(thigh.quaternion)<.002,"skinned MeshInstance follows clip joint")
	for i in 8:keep_step(actor,dt,Vector3(0,6,-3),false)
	check(actor.motion.active_state==&"jump_takeoff","jump-start authored")
	for i in 30:keep_step(actor,dt,Vector3(0,-5,-3),false)
	check(actor.motion.active_state==&"jump_air","airborne authored")
	for i in 9:keep_step(actor,dt,Vector3.ZERO,true)
	check(actor.motion.active_state==&"jump_land","landing authored")
	for i in 60:keep_step(actor,dt,Vector3.ZERO,true)
	check(actor.motion.active_state==&"idle","returns to locomotion/idle")
	var arm:Node3D=actor.arms[0][0]
	var idle_arm:=arm.quaternion
	for i in 23:keep_step(actor,dt,Vector3(0,5.7,0),false,false,false,true)
	check(actor.motion.active_state==&"climb" and arm.quaternion.angle_to(idle_arm)>.2,"downloaded ClimbUp motion affects actual arm")
	for i in 100:keep_step(actor,dt,Vector3(0,-5,-18),false,true)
	check(actor.motion.clip_weight<.01 and actor.open>.99,"authored clips yield to native flight and wings")
	for i in 100:keep_step(actor,dt,Vector3(10,5,-15),false,false,true)
	check(actor.hook>.99 and actor.motion.clip_weight<.01,"authored clips yield to web")
	check(actor.position.is_zero_approx(),"animation never writes character world root")
	actor.free()
	if failures.is_empty():
		print("NATIVE QUATERNIUS MOTION PASS: source imports / eight native clips / idle walk jog sprint / jump land / climb / overlays")
	else:
		push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
