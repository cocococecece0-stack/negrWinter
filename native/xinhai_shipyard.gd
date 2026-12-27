extends Node
## Owned by the southern terminal. Only materialise meshes while the source
## cell is in the streamed grid. Never modify the shared station cache.
const Steel = preload("res://native/xinhai_shipyard_steel.gd")
const CELL := Vector2i(120,3)
# Own generated buffers for one Xinhai visit. Streamed nodes and their
# texture bindings can disappear without rebuilding trusses on a return.
var meshes := {}
var city
var cell_id := 0
var weather := -1
var finish: ShaderMaterial
var lights: Array[OmniLight3D] = []

func _process(_dt: float):
	var cell = city.tiles.get(CELL)
	if not cell:
		if cell_id:
			cell_id = 0
			get_parent().machine.get_node("TravellingCrane").material_override = null
			get_parent().get_node("Pendant").material_override = null
			finish = null
			lights.clear()
		return
	if cell_id!=cell.get_instance_id():
		cell_id = cell.get_instance_id()
		_mount(cell)
		weather = -1
	if weather!=city.line.sky.mode:
		weather = city.line.sky.mode
		finish.set_shader_parameter("night",weather==1)
		finish.set_shader_parameter("wet",weather==3)
		for key in ["horizon","zenith"]:
			finish.set_shader_parameter(key,city.line.view.trim.get_shader_parameter(key))
		for lamp in lights: lamp.visible = weather==1 or weather==0

func _lamp(parent: Node3D, at: Vector3, tint: Color):
	var lamp := OmniLight3D.new()
	lamp.omni_range = 7.
	lamp.light_color = tint
	lamp.light_energy = 1.75
	lamp.position = at
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24.
	lamp.distance_fade_length = 7.
	parent.add_child(lamp)
	lights.append(lamp)

func _skin(node: MeshInstance3D):
	node.material_override = finish
	if city.Visual.mobile(): node.lod_bias = .69

func _mount(cell):
	lights.clear()
	finish = ShaderMaterial.new()
	finish.shader = preload("res://native/xinhai_shipyard.gdshader")
	for suffix in ["","_n","_arm"]:
		finish.set_shader_parameter("steel"+suffix,city.basic.get_shader_parameter("metal"+suffix))
	preload("res://native/street_finish.gd").bind(finish,"slab","concrete_slab_wall_02")
	_retain_street(cell)
	var yard = get_parent()
	_skin(yard.machine.get_node("TravellingCrane"))
	_skin(yard.get_node("Pendant"))
	var quay := cell.get_node("GantryWalk") as MeshInstance3D
	var shop = preload("res://native/xinhai_shipyard_shop.gd")
	if meshes.is_empty():
		meshes["apron"] = shop.new().apron()
		meshes["shed"] = shop.new().shed()
		meshes["shade"] = shop.new().shade()
		meshes["rack"] = shop.new().freight()
		meshes["crane"] = preload("res://native/xinhai_shipyard_crane.gd").new().build()
	var crane := cell.get_node("DockCrane") as MeshInstance3D
	crane.mesh = meshes.crane
	_skin(crane)
	quay.mesh = meshes.apron
	_skin(quay)
	for s: float in [-1.,1.]:
		var shed := Steel.place(quay,meshes.shed,"LoadingBay",91.,meshes.shade)
		shed.transform = Transform3D(Basis(Vector3.UP,PI if s>0. else 0.),Vector3(-20,0,7*s))
		_skin(shed)
		_lamp(shed,Vector3(0,4.42,1.56),Color("ffc485"))
		var stack := Steel.place(quay,meshes.rack,"SteelBins",77.)
		stack.transform = Transform3D(Basis(Vector3.UP,PI if s>0. else 0.),Vector3(32,0,s*6.))
		_skin(stack)

# The shop has its own columns, beams and detailed loads. Keep the original
# far-ring buffer and every physics owner. Only replace a complete match.
func _retain_street(cell: Node3D):
	var mm: MultiMesh = cell.get_node("CanalStreet").multimesh
	var raw: PackedFloat32Array = cell.get_meta("distant_street").duplicate()
	var retained := PackedFloat32Array()
	for i in range(0,raw.size(),20):
		raw[i+11] -= 300.
		var x := raw[i+3]
		if x>=-32. and x<=-8. and is_equal_approx(absf(raw[i+11]),7.):
			var size := Vector3(raw[i],raw[i+5],raw[i+10])
			if size.is_equal_approx(Vector3(1.25,12.2,1.25)): continue
			if size.is_equal_approx(Vector3(1.3,1.1,16.)): continue
			if size.is_equal_approx(Vector3(32.,.8,1.4)): continue
			if size.is_equal_approx(Vector3(4.8,2.18,3.)): continue
		retained.append_array(raw.slice(i,i+20))
	if retained.size()==(mm.instance_count-22)*20:
		mm.instance_count = retained.size()/20
		mm.buffer = retained
