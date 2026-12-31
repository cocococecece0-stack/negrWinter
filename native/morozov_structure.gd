extends Node3D
## Structural grid with finite, pooled rigid debris and persistent damage.
## Visual-only toy structural solver: not an engineering/FEM simulation.
signal section_collapsed(section_id: String)

@export var floors := 5
@export var columns := 3
@export var debris_lifetime := 8.0
@export var max_active_debris := 64

var world: Node
var sections: Array[String] = []
var nodes: Dictionary = {}
var bodies: Array[RigidBody3D] = []
var supports: Dictionary = {}
var effects: Dictionary = {}
var cascades := {}
var rng := RandomNumberGenerator.new()
var base_material := StandardMaterial3D.new()
var damaged_material := StandardMaterial3D.new()
var kit := preload("res://native/morozov_structural_kit.gd").new()

func _connect_effects():
	preload("core/causal_v4/zone.gd").bind_impacts(get_parent().get_node_or_null("CausalWorld"))

func build(state_manager: Node) -> void:
	_connect_effects.call_deferred()
	world = state_manager
	rng.seed = 2237
	base_material.albedo_color = Color(0.63, 0.66, 0.69)
	preload("res://native/morozov_surface_detail.gd").apply(base_material,"concrete")
	damaged_material.albedo_color = Color(0.42, 0.38, 0.36)
	world.state_changed.connect(_on_state_changed)
	for floor_index in floors:
		for column in columns:
			var id := "morozov/north/demo/floor_%02d/section_%02d" % [floor_index, column]
			var section := StaticBody3D.new()
			section.name = "Section_%d_%d" % [floor_index, column]
			section.position = Vector3((column - 1) * 3.8, 1.5 + floor_index * 2.9, 0)
			kit.build_module(section, base_material, floor_index == 0, column == 1)
			# Rubble remains visible after the corresponding shell is hidden.
			var fx := preload("res://native/morozov_damage_fx.gd").new()
			fx.name = "DamageFX_%d_%d" % [floor_index,column]
			fx.position = section.position
			add_child(fx)
			effects[id] = fx
			add_child(section)
			sections.append(id)
			nodes[id] = section
			supports[id] = "" if floor_index == 0 else "morozov/north/demo/floor_%02d/section_%02d" % [floor_index - 1, column]
			world.register_object(id, section)
	kit.detail.build(self)
	world.load_world()
	var saved = world.progress.get("cascades", {})
	if saved is Dictionary:
		for key in saved:
			if not effects.has(key) or not (saved[key] is Array):
				continue
			var chain := [key]
			for member in saved[key]:
				if supports.get(member, "") == chain.back():
					chain.append(member)
			cascades[key] = chain
	# Registering loaded states can emit signals before all sections exist.
	for id in sections:
		_on_state_changed(id, world.states[id])

func damage_section(id: String, amount: float = 100.0) -> void:
	if not world.states.has(id): return
	if nodes.has(id) and not effects.has(id):
		if nodes[id].visible: world.damage(id,amount)
		return
	world.begin_batch()
	var was_destroyed: bool = world.states[id].get("destroyed", false)
	if world.damage(id, amount) and not was_destroyed and world.states[id].get("destroyed", false):
		cascades[id] = [id]
		_spawn_debris(id)
		_cascade_from(id)
	world.progress["cascades"] = cascades.duplicate(true)
	world.end_batch()

func _cascade_from(id: String) -> void:
	# Collapse only directly unsupported elements above, bottom-up.
	var queue: Array[String] = [id]
	while not queue.is_empty():
		var fallen: String = queue.pop_front()
		for candidate in sections:
			if supports[candidate] != fallen or world.states[candidate].get("destroyed", false):
				continue
			if world.damage(candidate, 100.0):
				cascades[id].append(candidate)
				_spawn_debris(candidate)
				queue.append(candidate)

func _on_state_changed(id: String, state: Dictionary) -> void:
	if not effects.has(id):
		return
	var section: StaticBody3D = nodes[id]
	var destroyed: bool = state.get("destroyed", false)
	# WorldState has already applied visibility. The old collision layer
	# distinguishes a collapse or restore from an ordinary health change.
	if section.get_collision_layer_value(1) == destroyed:
		kit.detail.refresh()
	section.set_collision_layer_value(1, not destroyed)
	section.set_collision_mask_value(1, not destroyed)
	if destroyed:
		effects[id].show_collapse()
		section_collapsed.emit(id)
	else:
		effects[id].show_restored()
		# Rewind can restore a section while fragments are still flying.
		_clear_owned(id)

func _spawn_debris(id: String) -> void:
	var center: Vector3 = nodes[id].position
	for i in 6:
		if bodies.size() >= max_active_debris:
			var oldest: RigidBody3D = bodies.pop_front()
			if is_instance_valid(oldest):
				oldest.queue_free()
		# Older visible fragments settle when the active physics budget is full.
		if bodies.size()>=18:
			var settled:RigidBody3D=bodies[bodies.size()-18]
			if is_instance_valid(settled):
				settled.freeze=true
				settled.collision_layer=0
				settled.collision_mask=0
		var body := RigidBody3D.new()
		body.set_meta("section", id)
		body.mass = 4.0
		body.collision_layer = 4
		body.collision_mask = 1
		body.angular_velocity = Vector3(rng.randf_range(-4,4),rng.randf_range(-3,3),rng.randf_range(-4,4))
		body.position = center + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.8), rng.randf_range(-0.5, 0.5))
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.7, 0.55, 0.55)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		var visual := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = shape.size
		visual.mesh = cube
		visual.material_override = damaged_material
		body.add_child(visual)
		add_child(body)
		body.apply_central_impulse(Vector3(rng.randf_range(-4, 4), rng.randf_range(2, 8), rng.randf_range(-4, 4)))
		bodies.append(body)
		body.create_tween().tween_callback(_expire_debris.bind(body)).set_delay(debris_lifetime)

func _expire_debris(body: RigidBody3D) -> void:
	bodies.erase(body)
	if is_instance_valid(body):
		body.queue_free()

func _clear_owned(id: String) -> void:
	for body in bodies.duplicate():
		if is_instance_valid(body) and body.get_meta("section", "") == id:
			_expire_debris(body)

func rewind_section(id: String) -> bool:
	var targets := {}
	for member in cascades.get(id,[id]): targets[member] = {"destroyed":false}
	if world.clearance.is_valid() and not world.clearance.call(targets): return false
	world.begin_batch()
	var changed := false
	for member in cascades.get(id, [id]):
		if world.states[member].get("destroyed", false) and world.rewind_object(member):
			changed = true
	cascades.erase(id)
	world.progress["cascades"] = cascades.duplicate(true)
	world.end_batch()
	return changed

func rewind_all() -> void:
	var districts = get_parent().get_node_or_null("Districts")
	if districts and districts.district!=0:
		world.rewind_sector()
		return
	world.begin_batch()
	if world.rewind_sector():
		cascades.clear()
		world.progress.erase("cascades")
		for body in bodies.duplicate():
			_expire_debris(body)
	world.end_batch()

