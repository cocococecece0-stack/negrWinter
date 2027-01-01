extends CharacterBody3D
## First-person controller for Morozov. WASD, Shift, Space, E, F, R, X to change view.
@export var speed := 5.0
@export var sprint_speed := 8.0
@export var mouse_sensitivity := 0.0025
@export var stair_floor_angle := 48.0
var camera: Camera3D
var ray: RayCast3D
var structure: Node3D
var interiors: Node3D
var world: Node
var flight:=preload("flight/expedition.gd").new()
var touch_move := Vector2.ZERO
var touch_sprint := false
var touch_jump := false
var crouched:=false
var body_shape:CollisionShape3D
const Options=preload("interface/options.gd")

func posture(low:bool)->bool:
	if low==crouched: return true
	if low and (driver or passenger or not is_on_floor()): return false
	if not low:
		var probe:=PhysicsShapeQueryParameters3D.new()
		var top:=CapsuleShape3D.new()
		top.radius=.38
		top.height=1.76
		probe.shape=top
		probe.transform=global_transform
		probe.transform.origin.y+=.02
		probe.collision_mask=1
		if not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(): return false
	crouched=low
	# Preserve the existing transform datum for steps, triggers and saves.
	body_shape.shape.height=1.22 if low else 1.80
	body_shape.position.y=-.29 if low else 0.
	return true
var last_breach := ""
var viewmodel: Node3D
var driver
var passenger
var seat_owner:StaticBody3D
var shoulder: Node3D
var interior_world: Node
var life: Node

func toggle_view():
	if flight.enabled: return
	if passenger: return
	if driver:
		driver.car.cockpit=not driver.car.cockpit
		return
	if not is_physics_processing(): return
	if not shoulder:
		shoulder = preload("res://native/living/shoulder.gd").new()
		add_child(shoulder)
	if presentation():
		presentation().cancel_touch()
		# View changes preserve the independent movement and jump fingers.
		# Modal, vehicle and scene changes still cancel the complete gesture.
		var controls=get_parent().get_node("TouchControls")
		controls.menu_presses.clear()
		if controls.overlay: controls.overlay.phone_taps.clear()
	shoulder.toggle()


func _ready() -> void:
	floor_max_angle = deg_to_rad(stair_floor_angle)
	floor_snap_length = 0.35
	collision_layer = 2
	collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	body_shape=collider
	add_child(collider)
	camera = Camera3D.new()
	camera.position.y = 0.65
	camera.near = 0.07
	camera.fov = 72.0
	camera.current = true
	add_child(camera)
	viewmodel = preload("res://native/morozov_viewmodel.gd").new()
	viewmodel.name = "ExpeditionHands"
	camera.add_child(viewmodel)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -4.5)
	ray.collision_mask = 1
	ray.enabled = true
	camera.add_child(ray)
	if not OS.has_feature("headless") and not OS.has_feature("mobile") and not OS.get_cmdline_user_args().has("--touch"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func configure(s: Node3D, i: Node3D, w: Node) -> void:
	structure = s
	interiors = i
	world = w
	interior_world = preload("res://native/interior_world/stream.gd").new()
	interiors.add_child(interior_world)
	interior_world.setup(self)

func apply_look(relative: Vector2) -> void:
	if driver:
		driver.look(relative)
		return
	if flight.enabled:
		flight.scan(-relative*mouse_sensitivity)
		return
	viewmodel.look_impulse(relative)
	rotate_y(-relative.x * mouse_sensitivity)
	camera.rotate_x(-relative.y * mouse_sensitivity)
	camera.rotation.x = clampf(camera.rotation.x, -1.48, 1.48)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_R and not event.pressed and life: life.cancel_hold()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if not get_tree().paused and is_physics_processing() and not driver and not passenger:
			if event.keycode==KEY_V and world and not get_parent().debug_panel.visible:
				flight.toggle(self)
				get_viewport().set_input_as_handled()
				return
			if flight.enabled and event.keycode==KEY_Q:
				flight.pulse()
				get_viewport().set_input_as_handled()
				return
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			KEY_X: toggle_view()
			KEY_C: posture(not crouched)
			KEY_U: toggle_panel()
			KEY_K:
				var district=get_parent().get_node_or_null("Districts")
				if district: district.country.call_car()
			KEY_E:
				interact_aimed()
			KEY_F:
				damage_aimed()
			KEY_R:
				rewind_aimed()

func _physics_process(delta: float) -> void:
	if driver or passenger:
		if flight.enabled: flight.stop(self,false)
		return
	if flight.physics(self,delta): return
	# A conversation owns input, not the world clock. Keep the physical player
	# grounded without accepting held movement keys behind the modal.
	if life and is_instance_valid(life.dialogue) and life.dialogue.opened:
		velocity.x=0.
		velocity.z=0.
		velocity.y=0. if is_on_floor() else velocity.y-18.*delta
		touch_jump=false
		move_and_slide() # support may disappear while the rest of the world lives
		if not is_on_floor(): life.dialogue.close()
		return
	# The seat drives eye height during both approach and departure.
	if not is_instance_valid(seat_owner):
		camera.position.y=lerpf(camera.position.y,.115 if crouched else .65,1.-exp(-delta*13.))
	if crouched and (touch_jump or Input.is_key_pressed(KEY_SPACE)):
		posture(false)
		touch_jump=false
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif not crouched and (Input.is_key_pressed(KEY_SPACE) or touch_jump):
		velocity.y = 5.0
		if presentation(): presentation().in_jump=true
	# One edge per tap, including presses released between physics ticks.
	touch_jump = false
	var movement := Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		movement.y -= 1
	if Input.is_key_pressed(KEY_S):
		movement.y += 1
	if Input.is_key_pressed(KEY_A):
		movement.x -= 1
	if Input.is_key_pressed(KEY_D):
		movement.x += 1
	movement += touch_move
	var direction := global_transform.basis * Vector3(movement.limit_length(1.0).x, 0, movement.limit_length(1.0).y)
	var sprinting:bool=not crouched and (Input.is_key_pressed(KEY_SHIFT) or touch_sprint or (Options.values.autosprint and touch_move.length()>.85))
	var current_speed := 2.15 if crouched else (sprint_speed if sprinting else speed)
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	# Yield at shoulder distance. A tangential step stays free even
	# when a walking resident has just stopped to speak.
	for walker in get_tree().get_nodes_in_group("walking_resident"):
		if not walker.is_visible_in_tree(): continue
		var gap:Vector3=global_position-walker.global_position
		if absf(gap.y-.9)>1.25: continue
		gap.y=0.
		if gap.length_squared()>1.: continue
		var away:=gap.normalized() if gap.length_squared()>.0001 else global_basis.z
		var approach:=velocity.dot(away)
		var limit:=clampf((.66-gap.length())/maxf(.001,delta),-current_speed,1.65)
		if approach<limit: velocity+=away*(limit-approach)
	move_and_slide()
	viewmodel.clearance=camera.global_position.distance_to(ray.get_collision_point()) if ray.is_colliding() else 4.5
	viewmodel.update_pose(delta, get_real_velocity(), is_on_floor(), sprinting)

func aimed_id() -> String:
	if ray == null or structure == null or interiors == null:
		return ""
	ray.force_raycast_update()
	var core=get_parent().get_node_or_null("CausalWorld")
	if core:
		var tip:=ray.get_collision_point() if ray.is_colliding() else ray.to_global(ray.target_position)
		var facing:String=core.facing_at(ray.global_position,tip)
		if facing: return facing
	if not ray.is_colliding(): return ""
	var hit: Object = ray.get_collider()
	if hit and hit.get_parent().has_meta("zone_id") and core and core.has_zone(hit.get_parent().get_meta("zone_id")):
		return hit.get_parent().get_meta("zone_id")
	if hit and hit.has_meta("causal_zone"): return hit.get_meta("causal_zone")
	for id in structure.nodes:
		if structure.nodes[id] == hit:
			return id
	for id in interiors.devices:
		var node: Node = interiors.devices[id]["node"]
		if hit == node or node.is_ancestor_of(hit):
			return id
	return ""

func _city_action(rewind: bool) -> bool:
	var city = get_parent().get_node_or_null("Districts")
	if city and rewind and city.journey.rewind(): return true
	if city and city.bus.riding: return true
	if interior_world and interior_world.try_use(rewind): return true
	if city != null and city.night_city and not rewind: return city.night_city.use(self)
	if city != null and city.xinhai and not rewind:
		if city.line and city.line.use(self): return true
		var room = city.canal.port(city)
		if room and room.use(self):
			if not room.aboard: viewmodel.play_action("interact")
			return true
	if city != null and city.aurelia and city.chapter.use(rewind):
		viewmodel.play_action("rewind" if rewind else "interact")
		return true
	return false

func presentation():
	return get_parent().get_node_or_null("MotionV2") if is_inside_tree() else null

func toggle_panel() -> bool:
	if driver or passenger or aimed_id()!=interiors.POWER: return false
	if presentation(): presentation().attempt()
	if not interiors.toggle_cover(): return false
	viewmodel.play_action("interact")
	return true

func zone_action(id:String,kind:String)->bool:
	var core=get_parent().get_node_or_null("CausalWorld")
	if not core or not core.has_zone(id): return false
	match kind:
		"strike":
			var result:Dictionary=core.strike(id)
			if result.ok: viewmodel.play_action("break")
			return result.ok
		"inspect": return core.inspect(id)
		"restore":
			var last:String=core.last_hit(id)
			if last.is_empty() or not core.restore_id(last).ok: return false
			viewmodel.play_action("rewind")
			return true
	return false

func interact_aimed() -> bool:
	if flight.enabled: return false
	if driver: return driver.leave()
	if zone_action(aimed_id(),"inspect"): return true
	var yards=get_parent().get_node_or_null("Districts")
	if yards and (yards.country.rail.interact() or yards.country.sites.use() or yards.country.use_radio()): return true
	var manager=get_parent().get_node_or_null("Districts")
	if manager and manager.country.near_car():
		manager.country.tour.board()
		return true
	if presentation(): presentation().attempt()
	if _city_action(false): return true
	var id := aimed_id()
	if id.is_empty() and life: return life.try_use(false)
	if interiors.devices.has(id):
		var changed: bool = interiors.interact(id)
		if changed:
			viewmodel.play_action("interact")
		return changed
	return false

func damage_aimed() -> bool:
	var id := aimed_id()
	if zone_action(id,"strike"): return true
	if structure.nodes.has(id):
		last_breach = id
		structure.damage_section(id, 100.0)
		viewmodel.play_action("break")
		return true
	return false

func rewind_target() -> String:
	if not last_breach.is_empty() and world.states[last_breach].get("destroyed", false):
		var center: Vector3 = structure.nodes[last_breach].global_position
		var offset := center - camera.global_position
		if offset.length() < 5.5 and -camera.global_basis.z.dot(offset.normalized()) > .72:
			return last_breach
	return aimed_id()

func rewind_aimed() -> bool:
	if presentation(): presentation().cancel_touch()
	if zone_action(aimed_id(),"restore"): return true
	if _city_action(true): return true
	var id := rewind_target()
	if structure.nodes.has(id) and world.states[id].get("destroyed", false):
		if structure.rewind_section(id):
			viewmodel.play_action("rewind")
			return true
		return false
	if id.is_empty():
		return life.try_use(true) if life else false
	var changed: bool = world.rewind_object(id)
	if changed:
		viewmodel.play_action("rewind")
	return changed
