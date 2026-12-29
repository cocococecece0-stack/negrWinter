extends SceneTree
const Walker = preload("res://native/aurelia_walker.gd")
const Flow = preload("res://native/aurelia_flow.gd")
func _initialize(): call_deferred("_run")
func _run():
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.54,-3.43)
	camera.look_at(Vector3.UP)
	var actor:=Walker.new()
	root.add_child(actor)
	actor.setup(Color.WHITE,0,"Winter")
	actor.set_process(false)
	var layer=actor.acting.activity
	for role in [&"hail",&"survey",&"adjust",&"demur"]:
		actor.outfit="Guild" if role==&"adjust" else "Winter"
		layer.context={&"hail":&"shelter",&"survey":&"pier"}.get(role,&"")
		actor.busy=role==&"adjust"
		actor.speaking=role==&"demur"
		var peak:=0.
		var delta:=0.
		for k in 945:
			var q:=actor.rig.get_bone_pose_rotation(actor.joints[10])
			actor._process(1./60.)
			delta=maxf(delta,q.angle_to(actor.rig.get_bone_pose_rotation(actor.joints[10])))
			if layer.take==role: peak=maxf(peak,layer.envelope)
		print(role," envelope ",peak," peak elbow step degrees ",rad_to_deg(delta))
		assert(peak>.9 and delta<.39 and actor.position==Vector3.ZERO)
	var flow:=Flow.new(12)
	flow.enable_visits()
	actor.identify(11)
	actor.outfit="Office"
	actor.busy=true
	actor.speaking=false
	actor.acting.elapsed=.32
	for frame in 35: actor._process(1./60.)
	var mark:=Vector4(layer.phase,layer.envelope,layer.previous_phase,layer.fade)
	var key: StringName=layer.take
	assert(key==&"survey" and layer.envelope>.3)
	for frame in 98:
		flow.cursor+=1
		actor.sync_plaza(flow,false,Vector4(5.,0.,0.,2.),true,false)
		assert(actor.acting.exposure==0.)
		actor._process(1./60.)
	for frame in 98:
		flow.cursor-=1
		actor.sync_plaza(flow,true,Vector4(5.,0.,0.,2.),true,false)
		actor._process(1./60.)
	var returned:=Vector4(layer.phase,layer.envelope,layer.previous_phase,layer.fade)
	assert(key==layer.take and returned.distance_to(mark)<.0001)
	actor.free()
	print("PASS 4 layered takes and 98 reverse samples including gesture blend")
	quit()
