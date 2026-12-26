extends RefCounted
## Pedestrian-scale fronts. Each building owns its detail so it can be hidden,
## restored or culled independently, without changing its gameplay footprint.
const NAMES := ["TIDE BOOKS", "ASTRAL HOTEL", "NORTH QUAY", "ORIEL", "LUNA CINEMA", "ARC RECORDS", "SOLSTICE"]
var cube := BoxMesh.new()
var finishes: Array[Material] = []


func setup(stone: Material, alloy: Material, bronze: Material) -> void:
	finishes = [stone, alloy, bronze, _finish("203447", .23, .26), _finish("e4ceb1", .67, .03), _finish("234140", .59, .08)]
	# Tinted shopfronts are opaque environment-reflecting glass, not transparent
	# overlapping quads: they stay cheap and sort consistently in Mobile.
	var glass := finishes[3] as StandardMaterial3D
	glass.metallic_specular = .72


func _finish(hex: String, rough: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metallic
	return m


func _part(parts: Array, material: int, p: Vector3, size: Vector3) -> void:
	parts[material].append(Transform3D(Basis.from_scale(size), p))


func dress(parent: Node3D, w: float, d: float, h: float, facing: float, serial: int) -> void:
	var parts := [[], [], [], [], [], []]
	var wall := facing * w * .5
	var bays := 7
	var pitch := (d - 1.15) / bays
	var canopy := 5 if serial % 3 != 0 else 2
	var sill := 5.35
	# A real setback: the glazed door sits between projecting piers, transoms
	# and a shallow stone plinth, not painted on a uniformly flat face.
	_part(parts, 0, Vector3(wall + facing * .18, .23, 0), Vector3(.46, .46, d-.4))
	_part(parts, 1, Vector3(wall + facing * .18, 2.6, 0), Vector3(.42, 4.75, d-.45))
	for end in [-1.,1.]:
		# Milk-glass entrance sconces with a brass cap and mounting plate.
		var door_edge: float = end * (pitch * .48)
		_part(parts, 2, Vector3(wall + facing * .56, 2.63, door_edge), Vector3(.24, .56, .19))
		_part(parts, 4, Vector3(wall + facing * .70, 2.64, door_edge), Vector3(.18, .34, .14))
	for j in bays:
		var z := -d * .5 + .575 + (j + .5) * pitch
		var is_door := j == 3
		_part(parts, 3, Vector3(wall + facing * .418, 2.23, z), Vector3(.045, 3.64, pitch-.19))
		_part(parts, 0, Vector3(wall + facing * .36, 2.38, z-pitch*.5), Vector3(.76, 4.5, .23))
		_part(parts, 2, Vector3(wall + facing * .49, 3.07, z), Vector3(.10, .115, pitch-.14))
		_part(parts, 2, Vector3(wall + facing * .48, 2.17, z), Vector3(.09, 3.62, .066))
		if is_door:
			for sign_ in [-1., 1.]:
				_part(parts, 2, Vector3(wall + facing * .58, 1.38, z + sign_*.22), Vector3(.085, .67, .065))
		else:
			_part(parts, 0, Vector3(wall + facing * .30, .53, z), Vector3(.80, .19, pitch-.09))
	_part(parts, canopy, Vector3(wall + facing * .69, 4.28, 0), Vector3(1.48, .24, d-.19))
	_part(parts, 2, Vector3(wall + facing * 1.37, 4.25, 0), Vector3(.15, .28, d-.15))
	_part(parts, 1, Vector3(wall + facing * .25, 4.78, 0), Vector3(.55, .8, d-.30))
	_part(parts, 2, Vector3(wall + facing * .34, 5.23, 0), Vector3(.8, .095, d-.22))
	# Stepped corner piers, limestone stringcourses, handrails and bay brackets
	# have a silhouette and cast contact shadows when passing at street level.
	var floors := maxi(1, int(floor((h-sill)/3.65)))
	for level in floors:
		var y := sill + level * 3.65
		_part(parts, 0, Vector3(wall + facing * .13, y, 0), Vector3(.39, .19, d-.3))
		for j in 3:
			var z := (j - 1) * pitch * 1.95
			if (j + level + serial) % 3 == 0 and serial % 3 != 1:
				_part(parts, 0, Vector3(wall+facing*.6, y+.10, z), Vector3(1.3, .22, pitch*1.30))
				_part(parts, 2, Vector3(wall+facing*1.19, y+1., z), Vector3(.08, .09, pitch*1.30))
				_part(parts, 2, Vector3(wall+facing*1.19, y+.48, z), Vector3(.065, .065, pitch*1.30))
				for baluster in 7:
					_part(parts, 1, Vector3(wall+facing*1.19, y+.56, z+(baluster-3)*pitch*.20), Vector3(.055,.84,.055))
		for end in [-1., 1.]:
			_part(parts, 0, Vector3(wall+facing*.17, y+1.82, end*(d*.5-.47)), Vector3(.56, 3.50, .61))
	# Roof parapet and slightly inclined louvres for the mechanical enclosure.
	_part(parts, 0, Vector3(wall, h+.29, 0), Vector3(.45,.62,d+.17))
	for side in [-1.,1.]:
		_part(parts, 0, Vector3(0,h+.29,side*d*.5), Vector3(w,.62,.38))
		for n in 6:
			_part(parts, 1, Vector3(w*.11,h+.68+n*.25,side*(d*.34+.12)),Vector3(w*.37,.12,.24))
	var detail := Node3D.new()
	detail.name = "QuaysideFront"
	parent.add_child(detail)
	for i in parts.size():
		if parts[i].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cube
		mm.instance_count = parts[i].size()
		for n in mm.instance_count:
			mm.set_instance_transform(n,parts[i][n])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = mm
		instance.material_override = finishes[i]
		instance.visibility_range_end = 150. if i in [0,1] else 112.
		instance.visibility_range_end_margin = 12.
		if i in [2,3,4]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		detail.add_child(instance)
	var plaque := Label3D.new()
	plaque.text = NAMES[posmod(serial, NAMES.size())]
	plaque.font_size = 56
	plaque.pixel_size = .008
	plaque.outline_size = 0
	plaque.modulate = Color("efdfb8")
	plaque.position = Vector3(wall + facing*.55,4.78,0)
	plaque.rotation.y = facing * PI * .5
	plaque.visibility_range_end = 68.
	plaque.visibility_range_end_margin = 8.
	plaque.double_sided = false
	detail.add_child(plaque)
