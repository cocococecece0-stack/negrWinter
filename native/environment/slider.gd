extends RigidBody3D
## Loose tools slide in the plane of the counter. A locked vertical degree of
## freedom works on visual shelves without adding colliders under their owners.
## The proxy collides with the existing world only, never player/mission queries.
const SURFACES := { # dry friction, restitution
	"Spanner": Vector2(.34,.26), "Mallet": Vector2(.58,.19),
	"PR_Hammer": Vector2(.48,.21), "PR_Plane": Vector2(.57,.12)
}
var box := BoxShape3D.new()
var start := Vector3.ZERO
var stroke := 0.
var age := 0.
var friction := 0.
var bounce := 0.
var ticks := 0
var peak := 0.
var offset := Vector3.ZERO

func _init():
	collision_layer = 0
	collision_mask = 0
	freeze = true
	gravity_scale = 0.
	lock_rotation = true
	axis_lock_linear_y = true
	continuous_cd = true
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.
	physics_material_override = PhysicsMaterial.new()
	var part := CollisionShape3D.new()
	part.shape = box
	add_child(part)

func release():
	freeze = true
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	sleeping = true

func start_slide(item, spec: Vector3, impulse: Vector3):
	start = item.centre
	global_position = start
	# Inset at the bottom leaves the support outside the contact manifold.
	box.size = (item.half*Vector3(1.83,1.35,1.83)).max(Vector3.ONE*.009)
	mass = spec.x
	stroke = spec.y
	friction = SURFACES[item.kind].x
	bounce = SURFACES[item.kind].y
	physics_material_override.friction = friction
	physics_material_override.bounce = bounce
	offset = Vector3.ZERO
	peak = 0.
	ticks = 0
	age = 0.
	collision_mask = 1
	freeze = false
	sleeping = false
	linear_velocity = Vector3.ZERO
	apply_central_impulse(impulse)

func _integrate_forces(body: PhysicsDirectBodyState3D):
	if freeze: return
	ticks += 1
	age += body.step
	var delta := body.transform.origin-start
	delta.y = 0.
	var speed := body.linear_velocity
	speed.y = 0.
	var normal := delta.normalized()
	if delta.length_squared()>stroke*stroke:
		delta = normal*stroke
		if speed.dot(normal)>0.: speed = speed.bounce(normal)*bounce
	var pose := body.transform
	pose.origin = start+delta
	body.transform = pose
	body.linear_velocity = speed.move_toward(Vector3.ZERO,9.81*friction*body.step)
	offset = delta
	peak = maxf(peak,offset.length())
