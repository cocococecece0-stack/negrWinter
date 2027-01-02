extends Node3D
## The controller owns navigation, including reverse playback. The body consumes
## travelled metres. Never apply root motion to a path, hitbox or interaction.
const Motion = preload("res://native/courier_motion.gd")
const Visual = preload("res://native/morozov_visual_profile.gd")
const BONES = ["hips","chest","head","thigh_l","shin_l","boot_l","thigh_r","shin_r","boot_r","arm_l","fore_l","arm_r","fore_r"]
const Wardrobe = preload("res://native/human_v3/wardrobe.gd")
# A live walker holds its current template. Registry entries are weak and
# cannot retain a neighbourhood's skins or large portraits after streaming.
var cast_source:RefCounted
var bind_direct:=false
# All visual walkers share this per-render-frame admission budget. Explicit
# wardrobe/QA binds and the player never wait for a background pedestrian.
static var promotion_frame:=-1
static var admissions:=0
var sleep_left:=0.
var worn: Wardrobe
var person_id := -1
var response_v2=preload("res://native/animation_v2/cast.gd").new()
var dormant := true
var tone: Color
static var clips := {}
var detector: VisibleOnScreenNotifier3D
var mobile := Visual.mobile()
var rig_size := 0
var pose_updates := 0
var rig: Skeleton3D
var garment: MeshInstance3D
var outfit: String
var joints := PackedInt32Array()
var basis_to_clip: Quaternion
var clock := 0.
var stride := 0.
var cycle := 0.
var pace := 0.
var blend := 0.
var work := 0.
var seated := false
var sit_fraction := 0.
var is_player := false
var airborne := false
var life_action := &""
var life_pause := false
var engaged := false
var speaking := false
var memory: RefCounted
var face := preload("res://native/living/people_v4/expression.gd").new()
var acting := preload("res://native/human_v3/performance.gd").new()
var gesture := 0.
var busy := false
var looking := 0.
var lag := 0.
var previous := INF
var feet := preload("res://native/human_v3/grounding.gd").new()
var tick := 0.
var period := 0.
var wait_pose := 0.
var current_lod := ""
var cast_due := 0.
var motion := Motion.new()
# Explicit inspection API used by tools/living/check.gd only.
static func source(profile: String) -> Dictionary:
	var sample := {}
	for role in Wardrobe.START:
		var worn_sample: Wardrobe = Wardrobe.acquire(profile,Wardrobe.look(role,1,false))
		sample[role] = [worn_sample.mesh,worn_sample.skin]
	return sample

func identify(index: int):
	cast_due = 0.
	acting.seed(index)
	clock = .81*index
	scale = Vector3.ONE*(.944+.016*posmod(index*5,7))
	current_lod = ""

func setup(color: Color, index: int, role: String):
	outfit = role
	tone = color
	identify(index)
	# Copy only bind transforms. Instantiating the whole GLB here used to
	# create, upload and immediately free four costumes per new pedestrian.
	rig = Skeleton3D.new()
	add_child(rig)
	garment = MeshInstance3D.new()
	garment.custom_aabb = AABB(Vector3(-.78,-.25,-.95),Vector3(1.56,2.35,1.86))
	garment.visibility_range_end = 78.
	rig.add_child(garment)
	garment.skeleton = ^".."
	detector = VisibleOnScreenNotifier3D.new()
	detector.aabb = garment.custom_aabb
	add_child(detector)
	if not (is_player and bind_direct):
		# setup runs before placement in most districts. The notifier and
		# camera promote visible actors, even if they have never taken a step.
		_lod("mobile_far" if mobile and not is_player else "mobile",true)
		_apply(.016)
	if DisplayServer.get_name()!="headless":
		detector.screen_entered.connect(_wake)
		detector.screen_exited.connect(_sleep)
		set_process(is_player)

func _wake():
	sleep_left=0.
	if has_meta("driven_v4"):return
	feet.reset()
	tick = .19
	period = 0.
	previous = INF
	set_process(true)

func _sleep():
	if has_meta("driven_v4"):return
	if has_meta("cast_v4"):
		if mobile and not dormant and current_lod=="mobile":
			# Keep sharp pages for a brief glance away without ticking the
			# skeleton or allocating timers. No rebind on a fast camera pan.
			sleep_left=.38
			set_process(true)
		elif not is_player:set_process(false)
		return
	if not is_player: set_process(false)
	if current_lod!="mobile_far" and not dormant:
		garment.material_override = Wardrobe.material(person_id,"mobile_far",tone)
		dormant = true

func _bind(rest: Array):
	if rig_size==rest.size(): return
	garment.mesh = null
	garment.skin = null
	rig.clear_bones()
	rig_size = rest.size()
	for entry in rest:
		var id := rig.add_bone(entry[0])
		rig.set_bone_parent(id,entry[1])
		rig.set_bone_rest(id,entry[2])
	rig.reset_bone_poses()
	joints.clear()
	for label in BONES: joints.append(rig.find_bone(label))
	basis_to_clip = rig.get_bone_rest(joints[0]).basis.get_rotation_quaternion()

func _lod(profile: String, sleeping := false):
	if profile==current_lod and dormant==sleeping: return
	dormant = sleeping
	if not is_player and preload("res://native/actors/looks.gd").citizen(self,profile,sleeping):return
	person_id = Wardrobe.look(outfit,acting.index,is_player)
	worn = Wardrobe.acquire(profile,person_id)
	_bind(Wardrobe.rest[profile])
	garment.mesh = worn.mesh
	garment.skin = worn.skin
	garment.material_override = Wardrobe.material(person_id,"mobile_far" if sleeping else profile,tone)
	current_lod = profile
	garment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if profile=="mobile_far" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func sync_plaza(flow, rewind: bool, moving: Vector4, wet: bool, dark: bool):
	if not memory: memory = preload("res://native/human_v3/memory.gd").new()
	memory.sample(self,flow,rewind,moving,wet,dark)

func pose(distance: float, speed: float):
	pace = absf(speed)
	if distance!=stride and not memory: acting.reversing = distance<stride
	var jog := smoothstep(1.7,4.6,pace)
	var run := smoothstep(5.3,8.,pace)
	# Blend cadence, not the whole travelled distance, across the change
	# of gait. Limit the walk cycle at intermediate speeds.
	var length := maxf(lerpf(lerpf(1.306,5.506,jog),5.933,run)*scale.y,pace/1.45)
	# Integrate metres since the previous update, so accelerating midway
	# down a long route never divides the entire route by a new stride.
	cycle = fposmod(cycle+(distance-stride)/length,1.)
	stride = distance

func _process(dt: float):
	if sleep_left>0.:
		sleep_left=maxf(0.,sleep_left-dt)
		if sleep_left==0.:
			if current_lod=="mobile" and not dormant:_lod(current_lod,true)
			set_process(false)
		return
	if not is_visible_in_tree(): return
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var dist := camera.global_position.distance_to(global_position)
	response_v2.proximity(self,dist)
	# Visibility notifiers are driven by rendering. Headless physics tests
	# still have a camera and can reject actors entirely behind its eye.
	if not is_player and camera.is_position_behind(global_position+Vector3.UP) and dist>2.: return
	rig.visible = dist<78.
	if not rig.visible: return
	tick+=dt
	var interval := 0. if dist<12. else (.05 if dist<29. else (.11 if dist<48. else .18))
	if pace<.025 and not busy and dist>23. and (sit_fraction==0. or sit_fraction==1.): interval = .24
	# Desynchronise the first distant sample after a batch wakes up.
	# Keep the real accumulated pose time, including a change of tier.
	# A walker promoted to close range always samples on this frame.
	if interval!=period:
		period=interval
		wait_pose=interval
		if interval>=.11:
			wait_pose*=float(1+posmod(acting.index*7+person_id*5,19))/19.
	if tick<wait_pose:return
	wait_pose=interval
	if not is_player:
		cast_due -= tick
		if cast_due<=0. and (dist<30. or has_meta(&"site_cast")):
			cast_due = .15 if dist<6. else .47
			if preload("res://native/actors/looks.gd").reconcile(self):
				current_lod = ""
	var far := dist>(22. if current_lod=="mobile_far" else 25.)
	# Keep elbow and facial silhouette through the middle distance. Only
	# close actors need the independent 1K portraits and detail normals.
	var compact := mobile and dist>(9. if dormant else 11.)
	var promote:=mobile and not is_player and not far and (current_lod=="mobile_far" or (dormant and not compact))
	if promote:
		var frame:=Engine.get_process_frames()
		if promotion_frame!=frame:
			promotion_frame=frame
			admissions=0
		# First slot for any visible walker, second reserved for dialogue
		# range. Keep walking in the previous LOD when this frame is full.
		if admissions<(2 if dist<3. else 1):
			admissions+=1
			_lod("mobile",compact)
	elif far:
		_lod("mobile_far",true)
	else:
		_lod("pc" if not mobile and dist<10. else "mobile",compact)
	var yaw := global_rotation.y
	var delta_yaw := 0.
	if acting.hold:
		delta_yaw = 0.
	elif is_finite(previous):
		delta_yaw = angle_difference(previous,yaw)
		var turn := -delta_yaw
		lag = wrapf(lag+turn,-PI,PI)
		lag = move_toward(lag,0.,tick*minf(8.,1.4+absf(lag)*10.))
	else:
		lag = 0.
	previous = yaw
	rig.rotation.y = lag
	var gaze := to_local(camera.global_position) if dist<6. else Vector3.ZERO
	engaged = not is_player and dist<2.6 and gaze.z<-.1
	if not acting.hold and (dist<3. or absf(looking)>.00001): looking = 0. if is_player else lerpf(looking,clampf(atan2(-gaze.x,-gaze.z),-.6,.6) if dist<3. and gaze.z<.1 else 0.,1.-exp(-5.*tick))
	var span := minf(.18,tick)
	_apply(0. if acting.hold else span,gaze if dist<6. else Vector3.INF)
	if current_lod!="mobile_far" and (dist<6. or face.last!=Vector4.ZERO): face.sample(self,dist,gaze)
	if current_lod!="mobile_far" and dist<6.5 and not (acting.hold or seated or airborne or sit_fraction>0. or acting.landing<.23):
		feet.update(self,rig,joints,pace,cycle,delta_yaw,span)
	elif feet.active: feet.reset()
	tick = 0.

# Distant actors reuse Quaternius samples, never a mutable pose array.
func _sample(clip: StringName, phase: float) -> Array:
	if is_player or current_lod=="pc": return motion.sample_phase(clip,phase)
	var bins := 32 if current_lod=="mobile_far" else 128
	if not clips.has(clip): clips[clip] = {}
	var frame := posmod(roundi(phase*bins),bins)*(128/bins)
	var cache: Dictionary = clips[clip]
	if not cache.has(frame): cache[frame] = motion.sample_phase(clip,frame/128.)
	return cache[frame].duplicate()

func _apply(dt: float, local_eye:=Vector3.INF):
	pose_updates+=1
	clock+=dt*acting.rate*(-1. if acting.reversing else 1.)
	var weight := 1.-exp(-13.*dt)
	blend = lerpf(blend,smoothstep(.04,1.,pace),weight)
	work = move_toward(work,float(busy and pace<.16 and not (engaged or speaking)),3.6*dt)
	var jog := smoothstep(1.7,4.6,pace)
	var phase := cycle
	var sample: Array
	if blend<.999:
		sample = _sample(&"idle",clock/Motion.LIBRARY.get_animation(&"idle").length)
	if blend>.001:
		var walk := _sample(&"walk",phase)
		if outfit=="Office" and acting.index%2==1 and jog<1. and current_lod!="mobile_far":
			acting.overlay(walk,&"formal",phase,.83)
		if jog>0.: walk = motion.blend(walk,_sample(&"jog",phase),jog)
		if pace>5.3: walk = motion.blend(walk,motion.sample_phase(&"sprint",phase),smoothstep(5.3,8.,pace))
		sample = walk if blend>=.999 else motion.blend(sample,walk,blend)
	if is_player: sample = acting.flight(self,sample,dt)
	var sit := 1. if seated else sit_fraction
	var settle := smoothstep(0.,.095,sit)
	if sit>0.:
		# Flex both knees while keeping soles level. Hip drop follows the
		# arc of the thigh, rather than interpolating through the cushion.
		var angle := 1.383*sit
		sample[0] = sample[0].slerp(Quaternion.IDENTITY,sit)
		sample[1] = sample[1].slerp(Quaternion(Vector3.RIGHT,-.082-.39*sin(PI*sit)),sit)
		for leg in [3,6]:
			sample[leg] = sample[leg].slerp(Quaternion(Vector3.RIGHT,angle),settle)
			sample[leg+1] = sample[leg+1].slerp(Quaternion(Vector3.RIGHT,-angle),settle)
			sample[leg+2] = sample[leg+2].slerp(Quaternion.IDENTITY,settle)
		sample[13] = sample[13].lerp(Vector3(0,.496+.422*cos(angle)-.02*sin(angle),0),settle)
		for a in [9,11]:
			var inward := .33 if a==9 else -.33
			sample[a] = sample[a].slerp(Quaternion(Vector3.BACK,inward)*Quaternion(Vector3.RIGHT,.36),sit)
			sample[a+1] = sample[a+1].slerp(Quaternion(Vector3.RIGHT,1.05),sit)
	acting.arms(self,sample,sit,dt)
	sample[2] = Quaternion(Vector3.UP,.79*looking-.27*lag)*sample[2]
	if not is_player:response_v2.overlay(self,sample,dt,local_eye)
	var inverse := basis_to_clip.inverse()
	for i in 13:
		if joints[i]<0: continue
		var q: Quaternion = sample[i]*basis_to_clip
		var target := q if i==0 else inverse*q
		# An authored gesture can end in the same frame the dialogue layer
		# acquires the arms. Bound the actual angular step, not clip time.
		# Reverse samples and the Courier's hand IK keep their exact pose.
		if i>=9 and not is_player and not acting.reversing and dt>0. and pose_updates>1:
			var source:=rig.get_bone_pose_rotation(joints[i])
			if absf(source.dot(target))<cos(dt*6.):
				target=source.slerp(target,dt*12./source.angle_to(target))
		rig.set_bone_pose_rotation(joints[i],target)
	rig.set_bone_pose_position(joints[0],sample[13])
	if settle>=1.:
		rig.position.y = 0.
	else:
		var low := 1.
		var toe:=inverse*Vector3(0,-.105,-.18)
		var heel:=inverse*Vector3(0,-.105,.076)
		for side in 2:
			var ankle := rig.get_bone_global_pose(joints[5+3*side])
			low=minf(low,minf((ankle*toe).y,(ankle*heel).y))
		rig.position.y = clampf(-low,-.045,.124)*(1.-settle)
