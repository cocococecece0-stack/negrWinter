extends SceneTree
const Pose=preload("pose_adapter.gd")
const Looks=preload("res://assets/skins/v4/catalog.tres")
const Courier=preload("res://native/courier.gd")
const View=preload("res://native/morozov_viewmodel.gd")
func _initialize():call_deferred("_run")

func _run():
	var source=Courier.new()
	var view=View.new()
	root.add_child(source)
	root.add_child(view)
	var ticks:=0
	var max_gap:=0.
	var max_pin_error:=0.
	for tier in ["mobile","pc"]:
		for cut in Looks.outfits:
			var unit=Looks.courier(cut,tier)
			var rig: Skeleton3D=unit.find_children("*","Skeleton3D")[0]
			var fp=Looks.first_person(cut,tier)
			root.add_child(unit)
			root.add_child(fp)
			for name in Pose.SOCKETS.values():assert(rig.find_bone(name)>=0)
			for hz: int in [30,60]:
				var dt:=1./hz
				for frame in hz:
					var moving:=frame<hz*.5
					var velocity:=Vector3(0,0,-5.8 if moving else -2.)
					if frame==0:view.play_action("interact")
					if frame==int(hz*.6):view.play_action("rewind")
					source.animate(dt,velocity,not moving,false,0.,moving)
					view.update_pose(dt,velocity,moving,moving)
					Pose.retarget(source.rig,rig)
					Pose.hands(view,fp)
					ticks+=1
					for label in Pose.LEGACY:
						var a=source.rig.get_bone_global_pose(source.rig.find_bone(label))
						var b=rig.get_bone_global_pose(rig.find_bone(Pose.LEGACY[label]))
						assert(b.is_finite())
						max_gap=maxf(max_gap,b.origin.distance_to(a.origin))
					for side in ["Left","Right"]:
						var wrist=fp.get_node(side+"Wrist")
						assert(wrist.position.z<-.23 and wrist.transform.is_finite())
						assert(wrist.get_node("Grip"+side).global_position.z<-.29)
			for spot in 4:
				for k in 11:
					for side in 2:
						var target=Pose.grasp(fp,side,spot,lerpf(-.46,.46,k*.1))
						var id: String=["Left","Right"][side]
						var p=fp.get_node(id+"Wrist/Grip"+id)
						max_pin_error=maxf(max_pin_error,target.distance_to(p.global_position))
			fp.free()
			unit.free()
	print("MOTION ticks ",ticks," max ten-joint offset ",max_gap," max contact error ",max_pin_error)
	assert(max_gap<.001 and max_pin_error<.0001)
	view.free()
	source.free()
	print("PASS legacy rig, sockets, run/flight, FP interact/rewind and four contact fixtures")
	quit()
