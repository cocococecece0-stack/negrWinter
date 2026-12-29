extends RefCounted
const Visual = preload("res://native/morozov_visual_profile.gd")
const Carriage = preload("res://native/transport/carriage.gd")
const DIRECTORY := "res://assets/transport/pacific_gt/"
const AXLES := ["WheelLF", "WheelLR", "WheelRF", "WheelRR"]
const FULL_RANGE := 42.0
var paint: StandardMaterial3D
var brake: StandardMaterial3D
var glass: StandardMaterial3D
var cluster: ShaderMaterial

func _take(source: Node, label: String, target: Node3D) -> Node3D:
	var child := source.get_node(NodePath(label)) as Node3D
	source.remove_child(child)
	target.add_child(child)
	return child

func _finish(mesh: MeshInstance3D, distant: bool):
	mesh.visibility_range_begin = FULL_RANGE if distant else 0.
	mesh.visibility_range_end = 0. if distant else FULL_RANGE
	mesh.visibility_range_end_margin = 1.
	mesh.visibility_range_begin_margin = 1.
	for i in mesh.mesh.get_surface_count():
		var m := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if not m: continue
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		match m.resource_name:
			"Pacific Glazing":
				mesh.set_surface_override_material(i,glass)
			"Pacific Paint":
				if not paint: 
					paint = m.duplicate() as StandardMaterial3D
					paint.clearcoat_enabled = true
					paint.clearcoat = .42
					paint.clearcoat_roughness = .19
				mesh.set_surface_override_material(i,paint)
			"Pacific Instruments":
				if m.emission_texture:
					cluster = ShaderMaterial.new()
					cluster.shader = preload("res://native/transport/pacific_gt_cluster.gdshader")
					cluster.set_shader_parameter(&"panel",m.emission_texture)
					mesh.set_surface_override_material(i,cluster)
			"Pacific Brake Light":
				if not brake: brake = m.duplicate() as StandardMaterial3D
				mesh.set_surface_override_material(i,brake)

func _parent_variant(source: Node, label: String, pivot: Node3D, distant: bool):
	var src := source.get_node(NodePath(label)) as Node3D
	for child in src.get_children():
		if child is MeshInstance3D:
			src.remove_child(child)
			pivot.add_child(child, true)
			if distant: child.name = label+"Distant"
			_finish(child,distant)

func _moving_control(source: Node, label: String, car: Node3D, hanger: Node3D, tilt := 0.):
	var src := source.get_node(NodePath(label)) as Node3D
	hanger.position = src.position
	hanger.rotation.x = tilt
	car.add_child(hanger)
	var m := src.get_child(0) as MeshInstance3D
	src.remove_child(m)
	hanger.add_child(m)
	m.rotation.x = -tilt
	_finish(m,false)

func build(car):
	var near := load(DIRECTORY+("mobile" if Visual.mobile() else "pc")+".glb") as PackedScene
	var far := load(DIRECTORY+"far.glb") as PackedScene
	assert(near and far)
	var active := near.instantiate()
	var distant := far.instantiate()
	glass = car.glass
	glass.albedo_color = Color(.48,.55,.61,.14)
	glass.metallic = .12
	_finish(_take(active,"SculptedBody",car) as MeshInstance3D,false)
	var silhouette := _take(distant,"SculptedBody",car) as MeshInstance3D
	silhouette.name = "DistantBody"
	_finish(silhouette,true)
	for label: String in AXLES:
		var pivot := Node3D.new()
		pivot.name = label
		pivot.position = (active.get_node(NodePath(label)) as Node3D).position
		car.add_child(pivot)
		car.wheels.append(pivot)
		_parent_variant(active,label,pivot,false)
		_parent_variant(distant,label,pivot,true)
	for side: int in [-1,1]:
		var label := "DoorL" if side<0 else "DoorR"
		var leaf := Node3D.new()
		leaf.name = "DriverDoor" if side<0 else "PassengerDoor"
		leaf.position = (active.get_node(NodePath(label)) as Node3D).position
		car.add_child(leaf)
		car.leaves[side] = leaf
		_parent_variant(active,label,leaf,false)
		_parent_variant(distant,label,leaf,true)
		Carriage._box(Carriage._body(leaf,"DoorVolume"),Vector3(-side*.07,.104,.750),Vector3(.19,.80,1.48))
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side*.68,.61,-2.08)
		lamp.light_color = Color("d0deff")
		lamp.omni_range = 5.
		lamp.light_energy = .52
		lamp.visible = false
		car.add_child(lamp)
		car.head.append(lamp)
	_moving_control(active,"Steering",car,car.column,-.32)
	for label in ["BrakePedal","ThrottlePedal"]:
		var pedal := Node3D.new()
		_moving_control(active,label,car,pedal)
		car.pedals.append(pedal)
	var pivot := Node3D.new()
	pivot.name = "WiperHinge"
	pivot.position = (active.get_node("Wiper") as Node3D).position
	pivot.rotation.x = -1.79
	car.add_child(pivot)
	var blade := Node3D.new()
	pivot.add_child(blade)
	car.blades.append(blade)
	_parent_variant(active,"Wiper",blade,false)
	blade.get_child(0).rotation.x = 1.79
	car.add_child(car.gauge)
	assert(paint and brake)
	car.instrument = cluster
	car.paint = paint
	car.tail_material = brake
	active.free()
	distant.free()

