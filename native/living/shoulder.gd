extends Node3D
## Optional expedition view. Keep the first-person aim ray on the eye pivot
## and converge on its target. No camera movement feeds back into the capsule.
const Walker = preload("res://native/aurelia_walker.gd")
var actor := Walker.new()
var view := Camera3D.new()
var probe := PhysicsShapeQueryParameters3D.new()
var reach := 0.
var distance := 0.
var enabled := false
var player
var role := ""

func _ready():
	player = get_parent()
	actor.is_player = true
	actor.setup(Color("425669"),4,"Winter")
	actor.position.y = -.9
	add_child(actor)
	add_child(view)
	view.near = .067
	view.fov = player.camera.fov
	var sphere := SphereShape3D.new()
	sphere.radius = .21
	probe.shape = sphere
	probe.collision_mask = 1
	visible = false
	set_physics_process(false)

func toggle():
	enabled = not enabled
	set_physics_process(enabled)
	if not enabled:
		player.camera.make_current()
		player.viewmodel.visible = true
		visible = false
		reach = 0.

func _physics_process(dt: float):
	var eye: Camera3D = player.camera
	var city = player.get_parent().get_node_or_null("Districts")
	var outfit := "Winter"
	if city:
		if city.aurelia: outfit = "Office"
		elif city.xinhai: outfit = "Dock"
		elif city.night_city: outfit = "Guild"
	if role!=outfit:
		role = outfit
		actor.outfit = role
		actor.current_lod = "" # Keep courier identity through wardrobe changes.
	var aim := eye.global_basis
	var arm := aim*Vector3(.545,.322,2.84)
	probe.transform = Transform3D(Basis.IDENTITY,eye.global_position)
	probe.motion = arm
	var space := get_world_3d().direct_space_state
	var fraction := space.cast_motion(probe)[0]
	probe.motion = Vector3.ZERO
	# A sphere sweep ignores starting overlaps. At a wall, fall back
	# immediately to the existing eye, including its normal hand controls.
	if not space.intersect_shape(probe,1).is_empty(): fraction = 0.
	reach = minf(fraction,reach+dt*2.7)
	var close := reach<(.244 if visible else .31) or absf(eye.rotation.x)>1.2
	visible = not close
	player.viewmodel.visible = close
	if close:
		if not eye.current: eye.make_current()
		return
	if not view.current: view.make_current()
	view.far = eye.far
	view.global_position = eye.global_position+arm*reach
	var target := eye.global_position-aim.z*4.5
	if player.ray.is_colliding():
		target = player.ray.get_collision_point()
	view.look_at(target,Vector3.UP)
	var velocity: Vector3 = player.get_real_velocity()
	var local: Vector3 = player.global_basis.inverse()*velocity
	var speed := Vector2(local.x,local.z).length()
	var yaw := atan2(-local.x,-local.z) if speed>.4 else 0.
	var action: float = player.viewmodel.gestures.y
	actor.rotation.y = rotate_toward(actor.rotation.y,lerp_angle(yaw,0.,action),dt*7.6)
	actor.gesture = action
	actor.airborne = not player.is_on_floor()
	if not actor.airborne: distance+=dt*speed
	actor.pose(distance,speed)
