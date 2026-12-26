extends RefCounted
## Native animation layers for the Courier. The poses are retargeted from
## Quaternius's actual CC0 GLB tracks, not procedurally generated gait cycles.
## The controller never writes hero.position: game physics owns root motion.
const LIBRARY: AnimationLibrary = preload("res://assets/animations/courier_motion.tres")
const TRACKS := 13
const HIP_TRANSLATION := 13

var joints: Array[Node3D] = []
var hero: Node3D
var active_state := &"idle"
var active_time := 0.0
var cycle_phase := 0.0
var climb_phase := 0.05
var idle_clock := 0.0
var move_speed := 0.0
var move_yaw := 0.0
var clip_weight := 1.0
var mix_pose: Array = []
var last_grounded := true
var air_velocity := 0.0
var last_climbing := false
var last_flight := false


func bind(courier: Node3D) -> void:
	hero=courier
	joints.assign([courier.hips,courier.chest,courier.head,
		courier.legs[0][0],courier.legs[0][1],courier.legs[0][2],
		courier.legs[1][0],courier.legs[1][1],courier.legs[1][2],
		courier.arms[0][0],courier.arms[0][1],courier.arms[1][0],courier.arms[1][1]])
	mix_pose=sample(&"idle",0.0)


func reset() -> void:
	active_state=&"idle"
	active_time=0.0
	move_speed=0.0
	move_yaw=0.0
	last_grounded=true
	last_climbing=false
	last_flight=false
	air_velocity=0.0
	mix_pose=sample(&"idle",idle_clock)


func sample(name: StringName, seconds: float) -> Array:
	var clip: Animation=LIBRARY.get_animation(name)
	var phase:=fposmod(seconds,clip.length) if clip.loop_mode!=Animation.LOOP_NONE else clampf(seconds,0.0,clip.length)
	var result: Array=[]
	for i in TRACKS:
		result.append(clip.rotation_track_interpolate(i,phase).normalized())
	result.append(clip.position_track_interpolate(HIP_TRANSLATION,phase))
	return result


func sample_phase(name: StringName, phase: float) -> Array:
	return sample(name,LIBRARY.get_animation(name).length*phase)


func blend(a: Array,b: Array,weight:float) -> Array:
	var result: Array=[]
	for i in TRACKS:
		result.append(a[i].slerp(b[i],weight))
	result.append(a[HIP_TRANSLATION].lerp(b[HIP_TRANSLATION],weight))
	return result


func change_state(state:StringName) -> void:
	if active_state!=state:
		active_state=state
		active_time=0.0


func locomotion(dt:float) -> Array:
	var low:=smoothstep(.65,1.60,move_speed)
	var jog:=smoothstep(1.4,5.8,move_speed)
	var sprint:=smoothstep(5.9,9.1,move_speed)
	# Approximate stance travel measured from the source feet at original
	# playback speed (~.98 / 5.9 / 8.9 m/s): synchronize cadence to actual
	# velocity; the three clips share the same left-foot phase.
	var step_length:=lerpf(1.306,5.506,jog)
	step_length=lerpf(step_length,5.933,sprint)
	var base_rate:=lerpf(.75,1.071,jog)
	base_rate=lerpf(base_rate,1.50,sprint)
	var rate:=clampf(move_speed/maxf(step_length,.2),.0,base_rate*1.48)
	cycle_phase=fposmod(cycle_phase+dt*rate,1.0)
	var walk_pose:=sample_phase(&"walk",cycle_phase)
	var jog_pose:=sample_phase(&"jog",cycle_phase)
	var sprint_pose:=sample_phase(&"sprint",cycle_phase)
	var moving:=blend(blend(walk_pose,jog_pose,jog),sprint_pose,sprint)
	return blend(sample(&"idle",idle_clock),moving,low)


func floor_adjust(dt: float, grounded: bool, climbing: bool) -> void:
	if not grounded or climbing or clip_weight<.8:
		return
	# Preserve aerial phases in faster gaits, but don't let the actual boots
	# sink through the ground. Apply only a small visual hip correction.
	var low:=1.0
	for foot in [joints[5],joints[8]]:
		for sole in [Vector3(0,-.105,-.19),Vector3(0,-.105,.075)]:
			low=minf(low,hero.to_local(foot.to_global(sole)).y)
	var offset:=clampf(.009-low,-.038 if move_speed<2.2 else 0.0,.17)
	joints[0].position.y += offset if offset>0.0 else offset*(1.0-exp(-28.0*maxf(dt,.016)))


func apply(dt: float, velocity: Vector3, grounded: bool, flying: bool, web: bool, climbing: bool) -> void:
	if joints.size()!=TRACKS:
		return
	idle_clock+=dt
	var local:=hero.global_basis.inverse()*velocity
	var horizontal:=Vector2(local.x,local.z).length()
	move_speed=lerpf(move_speed,horizontal,1.0-exp(-9.5*dt))
	clip_weight=lerpf(clip_weight,0.0 if flying or web else 1.0,1.0-exp(-12.5*dt))
	# A flattened input heading directs the model, not the camera or
	# CharacterBody position. This prevents sideways/backward moonwalking
	# when the joystick's movement differs from the viewer heading.
	if horizontal>.25 and not climbing and not flying and not web:
		move_yaw=lerp_angle(move_yaw,atan2(-local.x,-local.z),1.0-exp(-9.0*dt))
	elif horizontal<.17 or climbing or flying or web:
		move_yaw=lerp_angle(move_yaw,0.0,1.0-exp(-6.5*dt))
	if flying or web:
		change_state(&"air_overlay")
	elif climbing:
		change_state(&"climb")
	elif not grounded:
		if last_grounded and velocity.y>1.2:
			change_state(&"jump_takeoff")
		elif active_state!=&"jump_takeoff" or active_time>.24 or velocity.y<-.3:
			change_state(&"jump_air")
	elif not last_grounded and (air_velocity< -2.0 or last_flight):
		change_state(&"jump_land")
	elif active_state!=&"jump_land" or active_time>=.43:
		change_state(&"locomotion" if move_speed>.18 else &"idle")
	active_time+=dt
	var goal: Array
	match active_state:
		&"climb":
			# ClimbUp_1m is the downloaded looping mantle action. Drive its
			# cycle by actual climb demand. Narrow the torso lean toward
			# the wall to suit our slim body clearance rather than altering
			# world traversal.
			var climb_speed:=maxf(horizontal,absf(velocity.y))
			climb_phase=fposmod(climb_phase+dt*minf(1.65,climb_speed*.27),1.0)
			goal=sample_phase(&"climb",climb_phase)
			goal[0]=Quaternion.IDENTITY.slerp(goal[0],.62)
			goal[1]=Quaternion.IDENTITY.slerp(goal[1],.52)
			var p: Vector3=goal[HIP_TRANSLATION]
			p.y=clampf(p.y,.84,.99)
			p.z=maxf(.06,p.z)
			goal[HIP_TRANSLATION]=p
		&"jump_takeoff":
			goal=sample_phase(&"jump_takeoff",smoothstep(0.,.24,active_time))
		&"jump_air", &"air_overlay":
			goal=sample(&"jump_air",active_time)
		&"jump_land":
			goal=blend(sample_phase(&"jump_land",clampf(active_time/.43,0.,1.)),
				locomotion(dt),smoothstep(.14,.43,active_time))
		_:
			goal=locomotion(dt)
	if not climbing:
		# Quaternius mannequin's exaggerated chest twist is softened a
		# little for the narrower flight pack, without replacing the clip.
		goal[1]=Quaternion.IDENTITY.slerp(goal[1],.82)
		goal[0]=Quaternion(Vector3.UP,move_yaw)*goal[0]
	var root_pose:Vector3=goal[HIP_TRANSLATION]
	if not climbing:
		root_pose=Basis(Vector3.UP,move_yaw)*Vector3(root_pose.x,root_pose.y,root_pose.z)
	goal[HIP_TRANSLATION]=root_pose
	mix_pose=blend(mix_pose,goal,1.0-exp(-19.0*maxf(dt,.016)))
	for i in TRACKS:
		joints[i].quaternion=joints[i].quaternion.slerp(mix_pose[i],clip_weight)
	joints[0].position=joints[0].position.lerp(mix_pose[HIP_TRANSLATION],clip_weight)
	floor_adjust(dt,grounded,climbing)
	last_grounded=grounded and not flying and not web and not climbing
	last_flight=flying or web
	last_climbing=climbing
	air_velocity=velocity.y
