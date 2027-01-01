extends "res://native/human_v3/qa/vehicle.gd"
## Keep Fleet's complete entry, wing, original angle probes and exit checks.
## Add real steering touches inside those seats. No direct rotation writes here.
const Layer = preload("res://native/human_v3/follow_through.gd")
var steered:=0
var bypassed:=0
var held:=0
var wrist_delta:=0.
var bend:=Vector2.ZERO
var peak_flex:=Vector2.ZERO
var neutral_error:=0.

func observe(rig: Skeleton3D, layer):
	for side in 2:
		var slot:=side*15+10 # middle phalanx of ring finger
		var b:int=layer.digits[slot]
		bend[side]=rig.get_bone_pose_rotation(b).angle_to(layer.neutral[slot])
		var wrist:=rig.find_bone("hand_l" if side==0 else "hand_r")
		wrist_delta=maxf(wrist_delta,rig.get_bone_pose_rotation(wrist).angle_to(
			rig.get_bone_rest(wrist).basis.get_rotation_quaternion()))
		if not rig.has_meta(&"finger_owner_mask"):
			peak_flex[side]=maxf(peak_flex[side],bend[side])

func steer(game, rig:Skeleton3D, layer):
	var control=game.ui.touch
	control.update_state()
	assert(game.mobile and control.driving)
	var callback:=observe.bind(rig,layer)
	layer.modification_processed.connect(callback)
	var pressure:=Vector2.ZERO
	var minima:=Vector2(2.,2.)
	var anchor:=0.
	var turns:=0
	for side in [-1,1]:
		var keys:Dictionary=control.drive_layout.boxes
		var at:Vector2
		if keys.has("STEER"):
			var slider:Rect2=keys.STEER
			at=slider.get_center()+Vector2(side*.448*slider.size.x,0.)
		else:
			at=keys.LEFT.get_center() if side<0 else keys.RIGHT.get_center()
		control.simulate(2,at,true)
		assert(control.pad.x*side>.7)
		var rotation:=0.
		for i in hz:
			await physics_frame
			rotation=maxf(rotation,absf(game.car.column.rotation.z))
			if i>2:
				pressure=Vector2(maxf(pressure.x,layer.release.x),maxf(pressure.y,layer.release.y))
				anchor=maxf(anchor,minf(layer.release.x,layer.release.y))
				minima=Vector2(minf(minima.x,bend.x),minf(minima.y,bend.y))
		assert(rotation>1.55)
		assert(layer.release.length()<.02 and bend.x>.5 and bend.y>.5)
		control.simulate(2,at,false)
		assert(control.pad.is_zero_approx())
		for i in hz:await physics_frame
		assert(absf(game.car.column.rotation.z)<.01)
		turns+=1
	print("REGRIP ",game.car.spec.key," turns=",turns," release=",pressure," min_bend=",minima,
		" held=",bend," both=",anchor," wrist=",wrist_delta)
	assert(minf(pressure.x,pressure.y)>.08 and anchor<.49)
	assert(minima.x<bend.x-.021 and minima.y<bend.y-.021)
	steered+=1
	if bypassed==0:
		for loan in [1,2,3,0]:
			rig.set_meta(&"finger_owner_mask",loan)
			for i in 4:await physics_frame
			for side in 2:
				if loan & (1<<side):
					neutral_error=maxf(neutral_error,bend[side])
					assert(bend[side]<.005)
					bypassed+=1
				else:
					assert(bend[side]>.5)
					held+=1
		rig.remove_meta(&"finger_owner_mask")
	layer.modification_processed.disconnect(callback)

func ticks(n:int):
	await super.ticks(n)
	if not current_scene or not current_scene.has_node("MotionV2"):return
	var host=current_scene.get_node("MotionV2")
	if host.driver.stage=="seated" and n>=hz:
		var rig:Skeleton3D=host.body.actor.rig
		await steer(current_scene,rig,rig.get_node("FollowThrough"))

func run():
	assert(Layer.allowance(Quaternion.IDENTITY,Quaternion.IDENTITY)>.999)
	assert(Layer.allowance(Quaternion(Vector3.UP,.22),Quaternion.IDENTITY)==0.)
	await super.run()
	print("REGRIP_SUMMARY hz=",hz," cars=",steered," bypass=",bypassed," held=",held," wrist=",wrist_delta," borrowed=",neutral_error)
	if steered!=8 or bypassed!=4 or held!=4 or wrist_delta>.005:quit(2)
	else:print("CAST8_REGRIP_PASS")
