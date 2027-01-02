extends RefCounted
## Optional upper-body layer. Called from the existing budgeted walker scheduler.
const Bank=preload("bank.gd")
var state:="wait"
var previous:=INF
var reaction:=0.
var cooldown:=0.
var age:=0.
var yaw:=0.
var current:=[]
var close:=false
const UPPER:=[1,2,9,10,11,12]
const STEP_BACK:=[0,6,7,8]

func proximity(actor,dist:float):
	if actor.is_player or not actor.is_inside_tree(): return
	if close and dist>6.:
		close=false
		actor.remove_from_group(&"motion_close")
		previous=INF
	elif not close and dist<5.:
		close=true
		actor.add_to_group(&"motion_close")

func overlay(actor,sample:Array,dt:float,delta:=Vector3.INF):
	if actor.is_player or not actor.is_inside_tree(): return
	if not delta.is_finite():
		var camera:Camera3D=actor.get_viewport().get_camera_3d()
		if not camera:return
		delta=actor.to_local(camera.global_position)
	var distance:=Vector2(delta.x,delta.z).length()
	if actor.current_lod=="mobile_far" or distance>19. or actor.acting.hold or actor.acting.reversing or actor.busy or actor.seated or actor.sit_fraction>.01 or actor.airborne:
		state="native"
		yaw=0.
		current.clear()
		previous=INF
		return
	cooldown=maxf(0.,cooldown-dt)
	reaction=maxf(0.,reaction-dt)
	if not actor.speaking and not actor.engaged and distance<1.52 and is_finite(previous) and previous-distance>dt*1.85 and previous-distance<.86 and cooldown<=0.:
		reaction=.91
		cooldown=2.9
	previous=distance
	var label:="wait"
	var talking:bool=actor.speaking or actor.engaged
	if talking: label="explain" if posmod(actor.acting.index+floori(actor.clock*.38),2)==0 else "nod"
	elif reaction>.625: label="flinch"
	elif reaction>0.: label="retreat"
	elif actor.pace>.12: label="walk"
	else:
		var segment:=posmod(actor.acting.index+floori(actor.clock*.19),5)
		if segment==0: label="scan"
		if actor.outfit=="Winter":
			if segment==1: label="cold"
			if segment==2: label="pockets"
	if label!=state:
		state=label
		age=0.
	age+=dt
	var target:=0.
	# Walker already tracks the speaker with the neck. Follow only the
	# residual angle and share the turn with the upper spine.
	if distance<4. and delta.z<-.15:
		target=clampf(atan2(-delta.x,-delta.z)-.79*actor.looking,-.36,.36)
	yaw=lerpf(yaw,target,1.-exp(-5.*dt))
	# Walker hands us a private sample. Reuse the per-actor filter buffer.
	if state!="walk" and state!="wait":
		var clip:=Bank.sample(state,age)
		var weight:=.54 if talking else .86
		for k in UPPER:sample[k]=sample[k].slerp(clip[k],weight)
		if state=="retreat":
			var withdraw:=sin(PI*clampf(age/.625,0.,1.))
			sample[0]=sample[0].slerp(clip[0],.37*withdraw)
			sample[13].z+=.073*withdraw
			for k in [6,7,8]:sample[k]=sample[k].slerp(clip[k],.46*withdraw)
	if absf(yaw)>.0001:
		sample[1]=Quaternion(Vector3.UP,yaw*.34)*sample[1]
		sample[2]=Quaternion(Vector3.UP,yaw*.66)*sample[2]
	if current.is_empty():
		current=sample.duplicate()
		return
	var alpha:=1.-exp(-14.*dt)
	for k in UPPER:
		current[k]=current[k].slerp(sample[k],alpha)
		sample[k]=current[k]
	# Warm the lower layer during the lead-in only. A walk/wait does
	# not consume filtered legs; the normal grounding path owns them.
	if state=="flinch" or state=="retreat":
		for k in STEP_BACK:current[k]=current[k].slerp(sample[k],alpha)
		current[13]=current[13].lerp(sample[13],alpha)
		if state=="retreat":
			for k in STEP_BACK:sample[k]=current[k]
			sample[13]=current[13]
	else:
		for k in STEP_BACK:current[k]=sample[k]
		current[13]=sample[13]
