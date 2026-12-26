extends Node3D
## Modular Soviet-era facade dressing for the Morozov test building.
## Section destruction controls the corresponding facade module.
@export var floors := 5
@export var columns := 3
var modules: Dictionary = {}
var world: Node
var concrete := StandardMaterial3D.new()
var trim := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()
var rust := StandardMaterial3D.new()

func build(state_manager: Node) -> void:
	world = state_manager
	concrete.albedo_color = Color(0.48, 0.50, 0.49)
	concrete.roughness = 0.95
	trim.albedo_color = Color(0.26, 0.32, 0.33)
	glass.albedo_color = Color(0.16, 0.25, 0.30)
	glass.metallic = 0.18
	glass.roughness = 0.17
	rust.albedo_color = Color(0.38, 0.23, 0.18)
	for floor_index in floors:
		for column in columns:
			var id := "morozov/north/demo/floor_%02d/section_%02d" % [floor_index, column]
			var module := Node3D.new()
			module.name = "Facade_%02d_%02d" % [floor_index, column]
			module.position = Vector3((column - 1) * 3.8, 1.5 + floor_index * 2.9, -1.18)
			add_child(module)
			modules[id] = module
			# Facade is a frame, never a solid wall across the opening.
			_box(module, Vector3(-1.36, 0, 0), Vector3(0.92, 2.72, 0.16), concrete)
			_box(module, Vector3(1.36, 0, 0), Vector3(0.92, 2.72, 0.16), concrete)
			_box(module, Vector3(0, 1.10, 0), Vector3(1.8, 0.52, 0.16), concrete)
			if not (floor_index == 0 and column == 1):
				_box(module, Vector3(0, -0.96, 0), Vector3(1.8, 0.76, 0.16), concrete)
				_box(module, Vector3(0, 0.24, -0.10), Vector3(1.75, 1.38, 0.08), trim)
				_box(module, Vector3(0, 0.24, -0.17), Vector3(1.49, 1.12, 0.04), glass)
				_box(module, Vector3(0, 0.24, -0.21), Vector3(0.08, 1.28, 0.08), trim)
				_box(module, Vector3(0, 0.24, -0.21), Vector3(1.72, 0.08, 0.08), trim)
				_box(module, Vector3(0, -0.53, -0.22), Vector3(2.1, 0.13, 0.44), concrete)
			_box(module, Vector3(0, -1.30, -0.11), Vector3(3.7, 0.10, 0.28), trim)
			if floor_index > 0 and column == 1:
				# A shallow balcony with a parapet and railing.
				_box(module, Vector3(0, -0.85, -0.60), Vector3(2.9, 0.16, 1.0), concrete)
				_box(module, Vector3(0, -0.30, -1.05), Vector3(2.9, 0.10, 0.10), rust)
				for bar in 7:
					_box(module, Vector3(-1.25 + bar * 0.42, -0.56, -1.05), Vector3(0.06, 0.54, 0.06), rust)
			if floor_index == 0 and column == 1:
				_box(module, Vector3(0, -1.36, -0.72), Vector3(2.6, 0.16, 0.9), concrete)
			module.visible = not world.states.get(id, {}).get("destroyed", false)
	world.state_changed.connect(_state_changed)

func _box(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material
	visual.position = position
	parent.add_child(visual)

func _state_changed(id: String, state: Dictionary) -> void:
	if modules.has(id):
		modules[id].visible = not bool(state.get("destroyed", false))
