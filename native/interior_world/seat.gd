extends StaticBody3D
## Seat occupancy is transient, like boarding. Never write a pose into the save.
const Stock = preload("res://native/streetside/stock.gd")
const Gothic = preload("res://assets/noctis/kit.gd")
var model := MeshInstance3D.new()
var clearance := .578
var drop := .37
var sitting := false
var user
var start: Vector3
var facing: float
var eye: Vector3
var fraction := 0.
var gothic := false

func install(city: int, variant: int):
	name = "ReadingSeat"
	gothic = city==3
	position = Vector3((-.796 if variant%2==0 else .796),0,.901)
	add_child(model)
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = .192
	shape.height = .455
	collider.shape = shape
	collider.position.y = .2275
	add_child(collider)
	set_physics_process(false)

func set_distance(far: bool, swivel: Mesh):
	if swivel:
		model.material_override = get_parent().skin
		model.mesh = swivel
	elif gothic:
		model.material_override = Gothic.Finish.stock("atelier")
		model.mesh = Gothic.mesh("PR_Taboret",far,"atelier")
	else:
		model.material_override = Stock._material("salon")
		model.mesh = model.material_override.get_meta("SeatFar" if far else "Seat")
	var bounds := model.mesh.get_aabb()
	var factor := .455/bounds.size.y
	# The hall's taboret was prepared as a wide side table. Keep its carved
	# legs but fit the stool to the actual sitting bay and cylinder.
	var width := minf(factor,.448/maxf(bounds.size.x,bounds.size.z))
	model.scale = Vector3(width,factor,width)
	model.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*model.scale
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func toggle(player):
	if user:
		sitting = false
		return
	if is_instance_valid(player.seat_owner) or not player.is_on_floor(): return
	var approach: Vector3 = global_position-player.global_position
	approach.y = 0.
	if approach.length()<clearance or approach.length()>1.76: return
	player.add_collision_exception_with(self)
	if player.test_move(player.global_transform,approach):
		player.remove_collision_exception_with(self)
		return
	user = player
	user.seat_owner = self
	start = user.global_position
	facing = user.rotation.y
	eye = user.camera.position
	sitting = true
	set_physics_process(true)

func _release():
	if is_instance_valid(user):
		user.seat_owner = null
		user.camera.position = eye
		if user.shoulder: user.shoulder.actor.sit_fraction = 0.
		user.remove_collision_exception_with(self)
	user = null
	fraction = 0.
	sitting = false
	set_physics_process(false)

func _exit_tree():
	if user: _release()

func _physics_process(dt: float):
	if not is_instance_valid(user) or global_position.distance_squared_to(user.global_position)>6.25:
		_release()
		return
	var moving: bool = Vector2(user.velocity.x,user.velocity.z).length_squared()>.05 or not user.is_on_floor()
	if moving: sitting = false
	var was := fraction
	fraction = move_toward(fraction,float(sitting),dt/.48)
	var slide := smoothstep(0.,.66,fraction)
	var settle := smoothstep(.38,1.,fraction)
	# Slide to and from the saved approach through collision-tested space. Manual
	# movement always wins. Restore the stool only once the capsule has cleared it.
	if not moving and was!=fraction:
		var goal := start.lerp(global_position,slide)
		var motion: Vector3 = goal-user.global_position
		motion.y = 0.
		if motion.length()<.25:
			if user.move_and_collide(motion): sitting = false
		else:
			sitting = false
		if sitting:
			user.rotation.y = lerp_angle(facing,global_rotation.y,slide)
			user.camera.rotation = user.camera.rotation.lerp(Vector3(-.16,0.,0.),minf(1.,dt*9.))
	user.camera.position = eye-Vector3.UP*(drop*settle)
	if user.shoulder: user.shoulder.actor.sit_fraction = settle
	if fraction==0.:
		var offset: Vector3 = user.global_position-global_position
		offset.y = 0.
		if offset.length()>=clearance: _release()
