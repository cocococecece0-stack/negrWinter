extends SceneTree
const Rig=preload("res://native/animation_v2/contract.gd")
func _initialize(): call_deferred("run")
func run():
	print("ENGINE ",Engine.get_version_info().string)
	for name in ["SkeletonModifier3D","LookAtModifier3D","TwoBoneIK3D","SkeletonIK3D","BoneMap"]:
		print("API ",name," ",ClassDB.class_exists(name))
		assert(ClassDB.class_exists(name))
	var sk:=Rig.neutral()
	assert(Rig.validate(sk,Rig.mapping(sk)).is_empty())
	var invalid:=Rig.mapping(sk)
	invalid.set_skeleton_bone_name("RightUpperLeg","LeftUpperLeg")
	assert(not Rig.validate(sk,invalid).is_empty())
	sk.free()
	var hero=load("res://native/courier.gd").new()
	root.add_child(hero)
	var errors:=Rig.validate(hero.rig,Rig.mapping(hero.rig),true)
	assert(errors.is_empty(),str(errors))
	assert(hero.legs[0][2] and hero.head and hero.frames.size()==2 and hero.tips.size()==2)
	var walker=load("res://native/aurelia_walker.gd").new()
	walker.is_player=true
	walker.setup(Color.WHITE,4,"Winter")
	root.add_child(walker)
	for profile in ["mobile","pc","mobile_far"]:
		walker._lod(profile)
		errors=Rig.validate(walker.rig,Rig.mapping(walker.rig),false,profile=="mobile_far")
		assert(errors.is_empty(),str(errors))
		print("BONES ",profile," ",walker.rig.get_bone_count())
	print("RIG_PASS v",Rig.VERSION," suit=",hero.rig.get_bone_count()," neutral=13 sockets=",Rig.SOCKETS.size())
	hero.queue_free()
	walker.queue_free()
	for i in 3: await process_frame
	quit()
