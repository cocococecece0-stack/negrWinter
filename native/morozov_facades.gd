extends Node3D
## Modular Soviet-era facade dressing for the Morozov test building.
## Section destruction controls the corresponding facade module.
@export var floors := 5
@export var columns := 3
var modules: Dictionary = {}
var world: Node
var detail := preload("res://native/morozov_instancing.gd").new()
var concrete := StandardMaterial3D.new()
var trim := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()
var rust := StandardMaterial3D.new()
var lit_glass := StandardMaterial3D.new()
var snow_cap := StandardMaterial3D.new()

func build(state_manager: Node) -> void:
	world = state_manager
	concrete.albedo_color = Color(0.48, 0.50, 0.49)
	concrete.roughness = 0.95
	preload("res://native/morozov_surface_detail.gd").apply(concrete, "concrete")
	trim.roughness = .39
	trim.metallic = .25
	trim.albedo_color = Color(0.26, 0.32, 0.33)
	glass.albedo_color = Color(0.16, 0.25, 0.30)
	glass.metallic = 0.18
	glass.roughness = 0.17
	rust.albedo_color = Color(0.38, 0.23, 0.18)
	rust.metallic = 0.58
	lit_glass.albedo_color = Color(0.82, 0.66, 0.39)
	lit_glass.emission_enabled = true
	lit_glass.emission = Color(1.0, 0.68, 0.31)
	lit_glass.emission_energy_multiplier = 1.6
	# Keep both glass groups under the original per-section visibility
	# controller. Each BoxMesh maps one cutaway, never the whole atlas.
	var rooms = preload("res://native/north/street.gd")._plate("res://assets/morozov_winter/rooms.png")
	lit_glass.emission_texture = rooms
	lit_glass.albedo_texture = rooms
	lit_glass.uv1_scale = Vector3(.216,.352,1.)
	lit_glass.uv1_offset = Vector3(.017,.115,0.)
	glass.albedo_texture = rooms
	glass.uv1_scale = Vector3(.204,.346,1.)
	glass.uv1_offset = Vector3(.527,.604,0.)
	snow_cap.albedo_color = Color(0.84, 0.90, 0.96)
	snow_cap.roughness = 0.93
	for floor_index in floors:
		for column in columns:
			var id := "morozov/north/demo/floor_%02d/section_%02d" % [floor_index, column]
			var module := Node3D.new()
			module.name = "Facade_%02d_%02d" % [floor_index, column]
			module.position = Vector3((column - 1) * 3.8, 1.5 + floor_index * 2.9, -1.18)
			add_child(module)
			modules[id] = module
			_courtyard(module, floor_index, column)
			# Facade is a frame, never a solid wall across the opening.
			_box(module, Vector3(-1.36, 0, 0), Vector3(0.92, 2.72, 0.16), concrete)
			_box(module, Vector3(1.36, 0, 0), Vector3(0.92, 2.72, 0.16), concrete)
			_box(module, Vector3(0, 1.10, 0), Vector3(1.8, 0.52, 0.16), concrete)
			if not (floor_index == 0 and column == 1):
				_box(module, Vector3(0, -0.96, 0), Vector3(1.8, 0.76, 0.16), concrete)
				_box(module, Vector3(0, 0.24, -0.10), Vector3(1.75, 1.38, 0.08), trim)
				_box(module, Vector3(0, 0.24, -0.17), Vector3(1.49, 1.12, 0.04), lit_glass if (floor_index * 7 + column * 3) % 5 < 2 else glass)
				_box(module, Vector3(0, 0.24, -0.21), Vector3(0.08, 1.28, 0.08), trim)
				_box(module, Vector3(0, 0.24, -0.21), Vector3(1.72, 0.08, 0.08), trim)
				_box(module, Vector3(0, -0.53, -0.22), Vector3(2.1, 0.13, 0.44), concrete)
				_box(module, Vector3(0, -0.44, -0.22), Vector3(1.96, 0.035, 0.38), snow_cap)
			_box(module, Vector3(0, -1.30, -0.11), Vector3(3.7, 0.10, 0.28), trim)
			_box(module, Vector3(0, 1.41, -0.12), Vector3(3.68, 0.055, 0.32), snow_cap)
			# The downpipe, brackets and rim snow share the section lifetime.
			if column!=1:
				var pipe_x := -1.7 if column==0 else 1.7
				_box(module,Vector3(pipe_x,0,-.19),Vector3(.12,2.9,.13),rust)
				for y in [-.82,.85]:
					_box(module,Vector3(pipe_x,y,-.18),Vector3(.2,.07,.21),trim)
			if floor_index > 0 and column == 1:
				_box(module,Vector3(0,-.23,-1.05),Vector3(2.89,.047,.11),snow_cap)
				for edge in [-1,1]:
					_box(module,Vector3(edge*1.41,-.30,-.62),Vector3(.075,.085,.88),rust)
				# A shallow balcony with a parapet and railing.
				_box(module, Vector3(0, -0.85, -0.60), Vector3(2.9, 0.16, 1.0), concrete)
				_box(module, Vector3(0, -0.30, -1.05), Vector3(2.9, 0.10, 0.10), rust)
				for bar in 7:
					_box(module, Vector3(-1.25 + bar * 0.42, -0.56, -1.05), Vector3(0.06, 0.54, 0.06), rust)
			if floor_index == 0 and column == 1:
				_box(module, Vector3(0, -1.36, -0.72), Vector3(2.6, 0.16, 0.9), concrete)
			module.visible = not world.states.get(id, {}).get("destroyed", false)
	detail.build(self)
	world.state_changed.connect(_state_changed)

# The player first sees the positive-Z elevation. Retain the open stair
# doorway and window voids. Every item here falls with its original support.
func _courtyard(module: Node3D, level: int, column: int):
	var z := 2.32
	var side := column-1
	for edge in [-1.,1.]:
		_box(module,Vector3(edge*1.83,0,z-.13),Vector3(.13,2.85,.38),concrete)
		_box(module,Vector3(edge*1.0,0,z),Vector3(.14,1.55,.23),trim)
	_box(module,Vector3(0,1.39,z-.16),Vector3(3.77,.15,.56),concrete)
	if level==4:
		_box(module,Vector3(0,1.53,1.18),Vector3(3.8,.17,2.98),snow_cap)
		_box(module,Vector3(.82,1.95,1.18),Vector3(.85,.78,.57),concrete)
		_box(module,Vector3(.82,2.37,1.18),Vector3(1.,.1,.71),snow_cap)
	if side==0: return
	_box(module,Vector3(0,.77,z),Vector3(2.16,.13,.22),concrete)
	_box(module,Vector3(0,-.63,z+.06),Vector3(2.2,.14,.46),concrete)
	_box(module,Vector3(0,-.53,z+.12),Vector3(2.12,.08,.35),snow_cap)
	_box(module,Vector3(.26*side,.04,z-.14),Vector3(.08,1.36,.09),trim)
	_box(module,Vector3(0,.42,z-.14),Vector3(1.93,.07,.09),trim)
	_box(module,Vector3(side*1.64,0,z+.1),Vector3(.11,2.91,.11),rust)
	if level==0: return
	_box(module,Vector3(0,-1.06,z+.45),Vector3(2.55,.16,1.09),concrete)
	_box(module,Vector3(0,-.65,z+.96),Vector3(2.55,.78,.09),trim if level%2==0 else rust)
	_box(module,Vector3(0,-.11,z+.96),Vector3(2.61,.08,.15),snow_cap)
	# Some households have enclosed their loggia. Attach the glazing to
	# the section like its balustrade, including when loading a collapsed save.
	if (level+column)%3==1:
		_box(module,Vector3(0,.59,z+.96),Vector3(2.44,1.27,.07),glass)
		_box(module,Vector3(0,1.26,z+.49),Vector3(2.64,.11,1.18),snow_cap)
		for i in 4:
			_box(module,Vector3(i*.81-1.215,.58,z+1.025),Vector3(.059,1.35,.08),trim)
		for edge in [-1.,1.]:
			_box(module,Vector3(edge*1.2,.59,z+.47),Vector3(.061,1.25,.93),glass)
	for i in 7:
		_box(module,Vector3(i*.4-1.2,-.56,z+1.02),Vector3(.045,.92,.055),trim)
	for edge in [-1.,1.]:
		_box(module,Vector3(edge*1.22,-.13,z+.46),Vector3(.075,.08,1.),trim)
		_box(module,Vector3(edge*1.22,-.56,z+.46),Vector3(.055,.87,.055),rust)

func _box(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> void:
	detail.box(material,position,size,parent)

func _state_changed(id: String, state: Dictionary) -> void:
	if modules.has(id):
		var intact := not bool(state.get("destroyed", false))
		if modules[id].visible==intact: return
		modules[id].visible = intact
		detail.refresh()
