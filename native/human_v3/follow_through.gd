extends SkeletonModifier3D
## Post-clip pose on the Courier's actual skeleton. Never sets the body transform,
## the reach targets, the wrist pivot or the driver's steering solution.
const DIGITS := ["thumb","index","middle","ring","little"]
const CURL := [.49, .78, .91, 1., 1.08]
const SEGMENT := [.63, .86, .46]
var digits := PackedInt32Array()
var neutral: Array[Quaternion] = []
var release := Vector2.ZERO
var prior_left := Vector2.ZERO
var prior_right := Vector2.ZERO
var previous_car := 0
var previous_angle := 0.
var powder := 0.
var garment_id := 0
var powder_step := -1
var torso := -1
var skull := -1
var last_tick := -1
var grip := 0.
var reach := 0.
var roll := 0.
var twist := 0.
var pitch := 0.
var samples := 0

static func install(source: WeakRef):
	var part: MeshInstance3D = source.get_ref()
	if not part or not part.is_inside_tree(): return
	var rig := part.get_parent() as Skeleton3D
	if not rig or rig.has_node(^"FollowThrough"): return
	var actor := rig.get_parent()
	if not actor or not actor.has_meta(&"driven_v4"): return
	var host := actor.get_parent()
	if not host or not host.has_method("wardrobe") or not host.has_method("snapshot"): return
	var layer := new()
	layer.name = "FollowThrough"
	for side in ["l","r"]:
		for digit in DIGITS:
			for segment in 3:
				var id := rig.find_bone("%s_%d_%s" % [digit,segment+1,side])
				if id<0:
					layer.free()
					return
				layer.digits.append(id)
				layer.neutral.append(rig.get_bone_rest(id).basis.get_rotation_quaternion())
	layer.torso = rig.find_bone("chest")
	layer.skull = rig.find_bone("head")
	rig.add_child(layer)

# Only the driving adapter knows where the palms go. Measure *relative*
# slip of its two settled contacts under a moving rim. Both hands keep
# pressure when the wheel is stationary, including at full lock.
func adjust_pressure(host, seated: bool, dt: float):
	var car = null
	if seated:
		car = host.game.player.driver.car if host.north and host.game.player.driver else (null if host.north else host.game.car)
	if not is_instance_valid(car):
		previous_car=0
		release=Vector2.ZERO
		return
	var axis: Vector3=car.spec.column
	var a: Vector3=host.driver.grips[0]-axis
	var b: Vector3=host.driver.grips[1]-axis
	var left:=Vector2(a.x,a.y)
	var right:=Vector2(b.x,b.y)
	var angle: float=car.column.rotation.z
	var id: int=car.get_instance_id()
	if id!=previous_car:
		release=Vector2.ZERO
	elif dt>0.:
		var turn:=angle_difference(previous_angle,angle)
		var slip:=Vector2(left.distance_to(prior_left.rotated(turn)),right.distance_to(prior_right.rotated(turn)))/dt
		var target:=Vector2.ZERO
		# The faster sliding hand re-grips. At least one hand remains closed.
		var side:=0 if slip.x>slip.y else 1
		var confidence:=smoothstep(.012,.16,absf(slip.x-slip.y))
		target[side]=smoothstep(.10,.54,slip[side])*confidence
		release=release.lerp(target,1.-exp(-19.*dt))
	previous_car=id
	previous_angle=angle
	prior_left=left
	prior_right=right

func dust(host, state: Dictionary, dt: float):
	if not host.north: return
	var amount:=0.
	if state.get("region_id","") in ["MOROZOV","CORRIDORS"] and not state.get("riding",false):
		var climate=host.game.get_node_or_null("Climate")
		if climate and not climate.indoors: amount=clampf(climate.snowfall,0.,1.)
	powder=move_toward(powder,amount,dt*(.26 if amount>powder else .52))
	var step:=roundi(powder*24.)
	if host.body.parts.is_empty():return
	var mesh_id: int=host.body.parts[-1].get_instance_id()
	if step==powder_step and mesh_id==garment_id:return
	powder_step=step
	garment_id=mesh_id
	for part in host.body.parts:
		if part is MeshInstance3D and part.name not in [&"Portrait",&"HairCards",&"Waterline",&"Gloves",&"FlightShield"]:
			part.set_instance_shader_parameter(&"powder",step/24.)

# Fade the additive channel when the underlying clip already curls the
# finger (dot products for 0.04 .. 0.21 rad). Never counter-rotate a joint.
static func allowance(base: Quaternion, rest: Quaternion) -> float:
	return smoothstep(.99449,.9998,absf(base.dot(rest)))

func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	if not rig or rig.get_bone_count()!=69: return
	var actor := rig.get_parent()
	if not actor or not actor.is_visible_in_tree(): return
	var host = actor.get_parent()
	if not host or not host.has_method("wardrobe"): return
	var state: Dictionary = host.last_capture
	if state.is_empty(): return
	var tick: int = state.tick
	# The renderer can evaluate the same pose repeatedly on a paused frame.
	# Always reapply the cached offsets. Advance only with the physics sample.
	if tick!=last_tick:
		var dt := clampf(float(tick-last_tick)/Engine.physics_ticks_per_second,0.,.08)
		if last_tick<0 or tick<last_tick or tick-last_tick>Engine.physics_ticks_per_second:
			previous_car=0
			release=Vector2.ZERO
			powder=0.
			powder_step=-1
			grip=0.
			reach=0.
			roll=0.
			twist=0.
			pitch=0.
		last_tick=tick
		samples+=1
		var motion = host.motion
		var applying: bool = not host.hands.active.is_empty()
		var riding: bool = state.get("riding",false)
		var steering: bool = host.driver.stage=="seated" and riding
		adjust_pressure(host,steering,dt)
		dust(host,state,dt)
		var free: bool = not (riding or applying or state.get("flying",false) or state.get("climbing",false))
		var stride := float(free and motion.state in ["travel","start","brake"] and motion.overlays.is_empty())
		var speed := smoothstep(.12,1.15,motion.last_speed)
		var run := smoothstep(2.1,6.2,motion.last_speed)
		var beat := sin(TAU*float(motion.cycles)-.42)*stride*speed
		var ease := 1.-exp(-15.*dt)
		# Shoulder counter-rotation trails the pelvis. Arrest the upper body
		# on braking, release the neck a little faster than the trunk.
		roll=lerpf(roll,beat*(.022+.014*run),ease)
		twist=lerpf(twist,beat*(.034+.028*run),ease)
		var braking := .042*float(motion.state=="brake")*stride
		pitch=lerpf(pitch,braking-.025*run*stride,ease)
		var closure := .75 if steering else .13+.19*run*stride
		if state.get("flying",false) and not riding:
			var velocity: Vector3=state.get("velocity",Vector3.ZERO)
			closure=lerpf(.21,.065,motion.opening*smoothstep(3.,29.,velocity.length()))
		grip=lerpf(grip,closure,1.-exp(-12.*dt))
		var contact := 0.
		if applying and not riding:
			var t: float = host.hands.elapsed
			contact=smoothstep(.04,.29,t)*(1.-smoothstep(.40,.655,t))
		reach=lerpf(reach,contact,1.-exp(-23.*dt))
	if not state.get("riding",false) and not state.get("flying",false) and not state.get("climbing",false) and host.hands.active.is_empty():
		var swing := Quaternion(Vector3.UP,roll)*Quaternion(Vector3.BACK,twist)*Quaternion(Vector3.RIGHT,pitch)
		rig.set_bone_pose_rotation(torso,rig.get_bone_pose_rotation(torso)*swing)
		var level := Quaternion(Vector3.UP,-.72*roll)*Quaternion(Vector3.BACK,-.55*twist)
		rig.set_bone_pose_rotation(skull,rig.get_bone_pose_rotation(skull)*level)
	# Optional loan from another pose owner. Left=1, right=2, both=3.
	var mask: int=rig.get_meta(&"finger_owner_mask",0)
	for side in 2:
		if (mask & (1<<side))!=0: continue
		var sign_x := -1. if side==0 else 1.
		for finger in 5:
			var relax: float=release[side]*(.28 if finger==0 else .52)
			var flex: float = grip*CURL[finger]*(1.-relax)
			if side==1 and not state.get("riding",false):
				# The index stays open to touch a latch. Other fingers cradle it.
				flex=lerpf(flex,.015 if finger==1 else .38*CURL[finger],reach)
			for segment in 3:
				var slot:=side*15+finger*3+segment
				var j:=digits[slot]
				var original:=rig.get_bone_pose_rotation(j)
				var bend:=flex*allowance(original,neutral[slot])
				if bend<.0001:continue
				var q := Quaternion(Vector3.UP,sign_x*bend*SEGMENT[segment])
				if finger==0: q=Quaternion(Vector3.RIGHT,-.59*bend)*q
				rig.set_bone_pose_rotation(j,original*q)
