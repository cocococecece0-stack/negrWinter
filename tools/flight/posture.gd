extends "res://tools/flight/pilot.gd"
## Retained courier and camera through the normal ground -> glide -> landing path.
## Angles are measured from imported skeleton joint positions, not controller inputs.
func report_pose(label:String) -> float:
	var actor=motion.body.actor
	var skel:Skeleton3D=actor.rig
	var head:Vector3=skel.get_bone_global_pose(actor.joints[2]).origin
	var hip:Vector3=skel.get_bone_global_pose(actor.joints[0]).origin
	var foot:Vector3=(skel.get_bone_global_pose(actor.joints[5]).origin+skel.get_bone_global_pose(actor.joints[8]).origin)*.5
	var chain:Vector3=(head-foot).normalized()
	var pitch_deg:=rad_to_deg(atan2(-chain.z,chain.y))
	var cam:=root.get_camera_3d()
	var hip_world:=skel.to_global(hip)
	var screen:=cam.unproject_position(hip_world)/root.get_visible_rect().size
	print("POSTURE ",label," axis_deg=",snappedf(pitch_deg,.1)," fwd=",snappedf(chain.dot(Vector3.FORWARD),.01)," speed=",snappedf(f.measured.length(),.1)," grade=",snappedf(f.grade,.01)," screen=",screen)
	check(not cam.is_position_behind(hip_world) and Rect2(.04,.04,.92,.92).has_point(screen),"hip outside viewport: "+label)
	if label=="cruise":
		# Single canonical landscape resolution; test composition, not device FPS.
		if root.get_visible_rect().size.aspect()>1.6:
			check(screen.y>.59 and screen.y<.76,"clear forward view in cruise")
		var tail:MeshInstance3D=motion.body.sails.tail
		var slipstream:Vector3=(motion.last_capture.get("wind",Vector3.ZERO)-f.measured).normalized()
		var alignment:float=tail.global_basis.z.normalized().dot(slipstream)
		print("SCARF downwind=",snappedf(alignment,.01))
		check(tail.is_visible_in_tree() and alignment>.86,"scarf trails behind rather than pointing up")
	return pitch_deg

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	launch()
	if not air():
		await finish()
		return
	key(KEY_SPACE,true)
	await hold(3.9)
	key(KEY_SPACE,false)
	await hold(1.4)
	var cruise:=report_pose("cruise")
	check(cruise>=67. and cruise<=100.,"head leads boots in glide")
	key(KEY_CTRL,true)
	await hold(.8)
	var dive:=report_pose("dive")
	check(dive>cruise+5.,"tuck follows descent")
	key(KEY_CTRL,false)
	await hold(.3)
	var recover:=report_pose("recover")
	check(recover>=45.,"recovery does not stand upright in free air")
	await hold(1.1)
	key(KEY_S,true)
	await hold(.3)
	var brake:=report_pose("brake")
	check(brake>=40.,"high speed brake does not hang legs")
	key(KEY_S,false)
	await land()
	await frames(ceili(.55*hz))
	check(motion.motion.opening<.01 and not motion.body.sails.tail.visible,"land releases the flight rig")
	await finish()
