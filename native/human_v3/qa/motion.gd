extends "res://tools/animation_v2/street.gd"
## Wave 7 preserves a held movement finger across the camera switch. Retain
## street.gd unchanged as an independent diagnostic of the old expectation.
var roll_peak:=0.
var flex_peak:=0.
var finger_peak:=0.
var wrist_peak:=0.
var weight_peak:=0.

func evaluated():
	var rig:Skeleton3D=v.body.actor.rig
	var layer=rig.get_node("FollowThrough")
	var finger:=rig.find_bone("ring_2_r")
	finger_peak=maxf(finger_peak,rig.get_bone_pose_rotation(finger).angle_to(
		rig.get_bone_rest(finger).basis.get_rotation_quaternion()))
	var wrist:=rig.find_bone("hand_r")
	wrist_peak=maxf(wrist_peak,rig.get_bone_pose_rotation(wrist).angle_to(
		rig.get_bone_rest(wrist).basis.get_rotation_quaternion()))
	weight_peak=maxf(weight_peak,layer.reach)
	roll_peak=maxf(roll_peak,absf(layer.roll))
	flex_peak=maxf(flex_peak,layer.grip)

func run():
	assert(args.has("--disposable") and args.has("--touch") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(6)
	game=current_scene
	game.ui.toggle("")
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	await ticks(hz)
	game=current_scene
	v=game.get_node("MotionV2")
	p=game.player
	pad=game.get_node("TouchControls")
	HUD=root.get_visible_rect().size
	tap_center=pad.stick_center(HUD)
	v.footstep.connect(cue)
	v.action_impact.connect(impact)
	var rig:Skeleton3D=v.body.actor.rig
	var layer=rig.get_node("FollowThrough")
	layer.modification_processed.connect(evaluated)
	await place(Vector3(0,1.1,19),PI)
	stick(Vector2(0,-.41))
	await line(2.75,false)
	touch(2,HUD*pad.ACTIONS.RUN)
	stick(Vector2(.48,-.87))
	await sample(int(hz*.4))
	check(v.motion.gait=="sprint" and p.touch_sprint,"sprint")
	touch(2,HUD*pad.ACTIONS.RUN,false,true)
	touch(1,tap_center,false,true)
	await sample(int(hz*.4))
	check(p.touch_move.is_zero_approx() and not p.touch_sprint,"release")
	check(roll_peak>.01 and flex_peak>.21 and finger_peak>.14,"post-clip pose")
	check(wrist_peak<.005,"wrist anchor")
	check(absf(layer.roll)<.003,"settled stop")
	for k in ["start","travel","brake"]:check(k in states,k)
	stick(Vector2.UP)
	p.toggle_view()
	await ticks(int(hz*.45))
	check(p.shoulder.enabled and v.body.last_mode==0 and v.body.lower.visible,"third person")
	check(pad.touches.has(1) and p.touch_move.length()>.15,"hold through view change")
	touch(1,tap_center,false,true)
	p.toggle_view()
	await ticks(6)
	check(v.body.last_mode==1 and p.touch_move.is_zero_approx(),"first person")
	await place(Vector3(-1.1,1.09,2.54))
	stick(Vector2(0,.49))
	await line(2.18,true)
	pad.reset_touches()
	await ticks(hz)
	await fixtures()
	check(weight_peak>.72,"index release at contact")
	print("CAST7_MOTION hz=",hz," roll=",roll_peak," hand=",flex_peak," actual_finger_rad=",finger_peak,
		" wrist=",wrist_peak," contact=",weight_peak," steps=",surfaces," errors=",errors)
	game.queue_free()
	await ticks(10)
	quit(int(not errors.is_empty()))
