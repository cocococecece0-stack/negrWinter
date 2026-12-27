extends Node3D
## Procedural interior and interactive infrastructure for the Morozov vertical slice.
## The state manager is authoritative: all interactions persist across sessions.
signal interaction_message(message: String)

var world: Node
var devices: Dictionary = {}
var visuals: Dictionary = {}
var door_colliders: Dictionary = {}
var powered := true
const Kit = preload("res://native/architecture_mesh.gd")

func build(state_manager: Node) -> void:
	world = state_manager
	world.state_changed.connect(_state_changed)
	_make_room(Vector3(-15, 0, -4), "Flat 01", Color(0.49, 0.56, 0.59))
	_make_room(Vector3(-15, 0, 5), "Flat 02", Color(0.58, 0.52, 0.45))
	_make_room(Vector3(15, 0, -4), "Shop", Color(0.45, 0.52, 0.47))
	_make_room(Vector3(15, 0, 5), "Workshop", Color(0.52, 0.49, 0.56))
	preload("res://native/morozov_courtyard.gd").wings(self)
	_register_device("morozov/north/demo/power/main", "power", Vector3(-5, 1.2, 12), true)
	_register_device("morozov/north/demo/flat01/door", "door", Vector3(-15, 1.3, -0.5), false)
	_register_device("morozov/north/demo/flat02/door", "door", Vector3(-15, 1.3, 8.5), false)
	_register_device("morozov/north/demo/shop/door", "door", Vector3(15, 1.3, -0.5), false)
	_register_device("morozov/north/demo/workshop/door", "door", Vector3(15, 1.3, 8.5), false)
	_register_device("morozov/north/demo/shop/light", "light", Vector3(15, 2.7, -4), true)
	_register_device("morozov/north/demo/flat01/light", "light", Vector3(-15, 2.7, -4), true)
	_register_device("morozov/north/demo/flat02/light", "light", Vector3(-15, 2.7, 5), true)
	_register_device("morozov/north/demo/workshop/light", "light", Vector3(15, 2.7, 5), true)
	_update_power()

func _box(parent: Node3D, position: Vector3, size: Vector3, color: Color, shell: Kit = null) -> Node3D:
	var root := StaticBody3D.new()
	root.position = position
	if shell:
		shell.box(position,size,color,Kit.PAINT)
	else:
		# Interactive doors and the breaker move independently of the shell.
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		visual.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		visual.material_override = material
		root.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	root.add_child(collider)
	parent.add_child(root)
	return root

func _make_room(origin: Vector3, label: String, tint: Color) -> void:
	var room := Node3D.new()
	room.name = label.replace(" ", "_")
	room.position = origin
	add_child(room)
	var shell := Kit.new()
	_box(room, Vector3(0, -0.1, 0), Vector3(8, 0.25, 7), Color(0.33, 0.35, 0.37), shell)
	_box(room, Vector3(0, 3, -3.5), Vector3(8, 6, 0.25), tint, shell)
	_box(room, Vector3(-4, 3, 0), Vector3(0.25, 6, 7), tint, shell)
	_box(room, Vector3(4, 3, 0), Vector3(0.25, 6, 7), tint, shell)
	_box(room, Vector3(-2.5, 3, 3.5), Vector3(3, 6, 0.25), tint, shell)
	_box(room, Vector3(2.5, 3, 3.5), Vector3(3, 6, 0.25), tint, shell)
	_box(room, Vector3(0, 3.15, 0), Vector3(8, .16, 7), tint, shell)
	_box(room, Vector3(0, 4.3, 3.5), Vector3(2, 3.4, .25), tint, shell)
	var walls := Kit.place(room,shell.bake(),"RoomShell",0.)
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	preload("res://native/morozov_rooms.gd").new().build(room, label)

func _register_device(id: String, kind: String, position: Vector3, initial_on: bool) -> void:
	var node := Node3D.new()
	node.name = id.get_file()
	node.position = position
	add_child(node)
	devices[id] = {"kind": kind, "node": node, "default": initial_on}
	if kind == "light":
		var lamp := OmniLight3D.new()
		lamp.light_energy = 1.1
		lamp.omni_range = 8.0
		lamp.light_color = Color(1.0, 0.79, 0.55)
		node.add_child(lamp)
		visuals[id] = lamp
	else:
		var shape_size := Vector3(1.4, 2.5, 0.18) if kind == "door" else Vector3(0.8, 1.0, 0.4)
		var block := _box(node, Vector3.ZERO, shape_size, Color(0.40, 0.29, 0.22) if kind == "door" else Color(0.24, 0.32, 0.36))
		visuals[id] = block
		if kind == "door":
			door_colliders[id] = block
	world.register_object(id, node, 1.0)
	if not world.states[id].has("active"):
		world.states[id]["active"] = initial_on
	_update_device(id)

func _state_changed(id: String, _state: Dictionary) -> void:
	if devices.has(id):
		_update_device(id)
		if devices[id]["kind"] == "power":
			_update_power()

func _update_device(id: String) -> void:
	if not devices.has(id):
		return
	var on: bool = world.states[id].get("active", devices[id]["default"])
	var kind: String = devices[id]["kind"]
	if kind == "door":
		var door: StaticBody3D = door_colliders[id]
		door.position.x = 1.52 if on else 0.0
		door.position.z = -.25 if on else 0.0
		door.visible = true
	elif kind == "light":
		var light: OmniLight3D = visuals[id]
		light.visible = on and powered
	else:
		var box: Node3D = visuals[id]
		box.rotation_degrees.z = 0 if on else 25

func _update_power() -> void:
	var id := "morozov/north/demo/power/main"
	if not world.states.has(id):
		return
	powered = world.states[id].get("active", true)
	for device_id in devices:
		if devices[device_id]["kind"] == "light":
			_update_device(device_id)

func interact(id: String) -> bool:
	if not devices.has(id):
		return false
	var before: Dictionary = world.states[id].duplicate(true)
	var after: Dictionary = before.duplicate(true)
	after["active"] = not bool(before.get("active", devices[id]["default"]))
	world.set_object_state(id, after)
	interaction_message.emit("%s: %s" % [id.get_file(), "ON" if after["active"] else "OFF"])
	return true

func get_device_ids() -> Array[String]:
	var result: Array[String] = []
	for id in devices:
		result.append(id)
	return result

