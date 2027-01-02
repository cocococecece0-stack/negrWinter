extends RefCounted
## Near-field visual constraints. All lengths in metres. Two probes at most
## 30 times per second. No translation ever feeds back to the campaign root.
var query := PhysicsRayQueryParameters3D.new()
var slopes := [Vector3.UP,Vector3.UP]
var heights := Vector2.ZERO
var valid := [false,false]
var locked := [false,false]
var pins := [Vector3.ZERO,Vector3.ZERO]
var offset := 0.
var until_probe := 0.
var probes := 0
var correction := 0.
var turn := 0.
var turn_mix := 0.
var active := false
var last := Vector3.INF

func _init():
	query.collision_mask = 1
	query.hit_from_inside = false

func reset():
	active = false
	valid.fill(false)
	locked.fill(false)
	slopes.fill(Vector3.UP)
	correction=0.
	turn=0.
	heights = Vector2.ZERO
	offset = 0.
	turn_mix = 0.
	until_probe = 0.
	last = Vector3.INF

func _floor(actor: Node3D, rig: Skeleton3D, joints: PackedInt32Array):
	var space := actor.get_world_3d().direct_space_state
	var level := actor.global_position.y
	for side in 2:
		var foot := rig.get_bone_global_pose(joints[5+side*3])
		var at := rig.to_global(foot.origin)
		query.from = Vector3(at.x,level+.315,at.z)
		query.to = Vector3(at.x,level-.35,at.z)
		var hit := space.intersect_ray(query)
		probes+=1
		valid[side] = not hit.is_empty() and hit.normal.y>.68
		if valid[side]:
			# Bring the spatial normal back through the actor yaw and the
			# independently lagged rig. Ignore costume scale.
			var slope: Vector3 = rig.global_basis.orthonormalized().inverse()*hit.normal
			var point: Vector3 = slopes[side]
			slopes[side] = point.slerp(slope,.69)
			heights[side] = clampf((hit.position.y-level)/actor.scale.y,-.246,.246)
		else:
			slopes[side] = Vector3.UP
			heights[side] = 0.
			locked[side] = false

# Two-bone analytic solve. Preserve the clip's ankle roll and orient the knee
# toward the actor's forward plane even at near extension.
static func _leg(rig: Skeleton3D, joints: PackedInt32Array, leg: int, target: Vector3):
	var thigh := rig.get_bone_global_pose(joints[leg])
	var knee := rig.get_bone_global_pose(joints[leg+1])
	var ankle := rig.get_bone_global_pose(joints[leg+2])
	var femur := knee.origin-thigh.origin
	var tibia := ankle.origin-knee.origin
	var line := target-thigh.origin
	var a := femur.length()
	var b := tibia.length()
	var d := clampf(line.length(),absf(a-b)+.001,a+b-.0001)
	var axis := line.normalized()
	var pole := Vector3.FORWARD.slide(axis).normalized()
	var bend := femur.slide(axis)
	if bend.length_squared()>.0004 and bend.dot(pole)>0.:
		pole = pole.lerp(bend.normalized(),.64).normalized()
	var along := (a*a-b*b+d*d)/(2.*d)
	var upper := axis*along+pole*sqrt(maxf(a*a-along*along,0.))
	var lower := axis*d-upper
	var thigh_rot := Quaternion(femur.normalized(),upper.normalized())*thigh.basis.get_rotation_quaternion()
	var shin_rot := Quaternion(tibia.normalized(),lower.normalized())*knee.basis.get_rotation_quaternion()
	var hip_rot := rig.get_bone_global_pose(joints[0]).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(joints[leg],(hip_rot.inverse()*thigh_rot).normalized())
	rig.set_bone_pose_rotation(joints[leg+1],(thigh_rot.inverse()*shin_rot).normalized())
	rig.set_bone_pose_rotation(joints[leg+2],(shin_rot.inverse()*ankle.basis.get_rotation_quaternion()).normalized())

func update(actor: Node3D, rig: Skeleton3D, joints: PackedInt32Array,
		speed: float, cycle: float, yaw_delta: float, dt: float):
	if not last.is_finite() or actor.global_position.distance_squared_to(last)>1.: reset()
	last = actor.global_position
	active = true
	until_probe-=dt
	if until_probe<=.0001:
		_floor(actor,rig,joints)
		until_probe = 1./30. if speed>.08 or absf(yaw_delta)>.001 else .1
	if not valid[0] and not valid[1]: return
	turn = fposmod(turn+absf(yaw_delta)/(PI*.67),1.)
	turn_mix = move_toward(turn_mix,float(absf(yaw_delta)>.24*dt and speed<.3),dt*7.)
	# On a stair keep enough reach for the downhill leg. The other knee bends.
	var low := minf(heights.x,heights.y)
	offset = move_toward(offset,low,dt*2.3)
	rig.position.y+=offset
	var correction_rate := 1.-exp(-28.*dt)
	correction = lerpf(correction,absf(heights.x-heights.y),correction_rate)
	for side in 2:
		if not valid[side]: continue
		var leg := 3+3*side
		var ankle := rig.get_bone_global_pose(joints[leg+2]).origin
		var target := ankle
		var phase := fposmod(cycle+.5*side,1.)
		var contact := smoothstep(.035,.132,phase)*(1.-smoothstep(.31,.458,phase))
		contact *= 1.-smoothstep(1.9,3.8,speed)
		if speed<.095: contact = 0.
		if contact>.001:
			if not locked[side]:
				pins[side] = rig.to_global(ankle)
				locked[side] = true
			var drift := rig.to_local(pins[side])-ankle
			drift.y = 0.
			target+=drift.limit_length(.084)*contact
		else: locked[side] = false
		var swing := smoothstep(.58,.77,phase)*(1.-smoothstep(.81,.98,phase))
		var lift := maxf(0.,sin(TAU*(turn+.5*side)))*turn_mix*.053
		if speed>.12: lift += swing*minf(correction*.39,.079)
		var floor_delta := heights[side]-offset
		# Slow stance uses a level sole. At toe-off, preserve the rolled heel.
		target.y += floor_delta+lift
		var planted := .108+heights[side]-rig.position.y
		target.y = lerpf(target.y,planted,contact*.78)
		if speed<.1: target.y = planted+lift
		if target.distance_squared_to(ankle)>.000002:
			_leg(rig,joints,leg,target)

		# Match pitch and bank only while bearing weight. Preserve toe-off
		# and the source heading. No additional rays on the mobile profile.
		var support := (1.-turn_mix) if speed<.1 else contact
		var slope: Vector3 = slopes[side]
		if support>.01 and slope.y<.9999:
			var boot := rig.get_bone_global_pose(joints[leg+2]).basis.get_rotation_quaternion()
			var sole: Vector3 = boot*(actor.basis_to_clip.inverse()*Vector3.UP)
			var tilt := Quaternion(sole.normalized(),slope.normalized())
			var amount := minf(support,.54/maxf(.001,tilt.get_angle()))
			var goal := Quaternion.IDENTITY.slerp(tilt,amount)*boot
			var shin := rig.get_bone_global_pose(joints[leg+1]).basis.get_rotation_quaternion()
			rig.set_bone_pose_rotation(joints[leg+2],(shin.inverse()*goal).normalized())
