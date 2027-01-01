extends SkeletonModifier3D
## Post-clip pose on the Courier's actual skeleton. Never sets the body transform,
## the reach targets, the wrist pivot or the driver's steering solution.
const DIGITS := ["thumb","index","middle","ring","little"]
const CURL := [.49, .78, .91, 1., 1.08]
const SEGMENT := [.63, .86, .46]
var digits := PackedInt32Array()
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
	layer.torso = rig.find_bone("chest")
	layer.skull = rig.find_bone("head")
	rig.add_child(layer)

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
		if last_tick<0 or tick-last_tick>Engine.physics_ticks_per_second:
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
		grip=lerpf(grip,closure,1.-exp(-12.*dt))
		var contact := 0.
		if applying:
			var t: float = host.hands.elapsed
			contact=smoothstep(.04,.29,t)*(1.-smoothstep(.40,.655,t))
		reach=lerpf(reach,contact,1.-exp(-23.*dt))
	if not state.get("riding",false) and host.hands.active.is_empty():
		var swing := Quaternion(Vector3.UP,roll)*Quaternion(Vector3.BACK,twist)*Quaternion(Vector3.RIGHT,pitch)
		rig.set_bone_pose_rotation(torso,rig.get_bone_pose_rotation(torso)*swing)
		var level := Quaternion(Vector3.UP,-.72*roll)*Quaternion(Vector3.BACK,-.55*twist)
		rig.set_bone_pose_rotation(skull,rig.get_bone_pose_rotation(skull)*level)
	for side in 2:
		var sign_x := -1. if side==0 else 1.
		for finger in 5:
			var flex: float = grip*CURL[finger]
			if side==1:
				# The index stays open to touch a latch. Other fingers cradle it.
				flex=lerpf(flex,.015 if finger==1 else .38*CURL[finger],reach)
			for segment in 3:
				var j := digits[side*15+finger*3+segment]
				var q := Quaternion(Vector3.UP,sign_x*flex*SEGMENT[segment])
				if finger==0: q=Quaternion(Vector3.RIGHT,-.59*flex)*q
				rig.set_bone_pose_rotation(j,rig.get_bone_pose_rotation(j)*q)
