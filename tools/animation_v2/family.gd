extends SceneTree
const Lease=preload("res://native/actors/household.gd")
func _initialize():call_deferred("run")
func run():
	var model=Lease.new()
	var host:=Node3D.new()
	root.add_child(host)
	for far in [false,true]:
		var prev:=0.
		for stage in ["infant","child","teen","adult"]:
			assert(model.mount(host,stage,far))
			assert(host.get_child_count()==1)
			var info=model.profile()
			assert(not info.allowed_target and not info.social_pair)
			if stage=="infant":
				assert(info.carried and not model.skeleton)
				continue
			assert(model.rest.y>prev)
			prev=model.rest.y
			var lowest:=INF
			for i in 64:
				model.show_pose(i*.027,i/30.,i>0)
				for index in [5,8]:
					var point:Vector3=model.skeleton.get_bone_global_pose(model.indices[index]).origin
					assert(point.is_finite())
					lowest=minf(lowest,point.y)
			assert(lowest>0. and lowest<.145)
			print(stage," far=",far," hips=",prev," low_ankle=",lowest)
		for id in Lease.Looks.PARTNERS:
			assert(not model.mount(host,"teen",far,id))
			assert(model.mount(host,"adult",far,id))
			assert(model.profile().social_pair and model.profile().portrait.visible)
	model.release()
	assert(host.get_child_count()==0)
	host.free()
	print("FAMILY_PASS")
	quit()
