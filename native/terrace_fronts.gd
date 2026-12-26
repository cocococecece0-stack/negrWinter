extends RefCounted
## Pedestrian-scale fronts. Each building owns its detail so it can be hidden,
## restored or culled independently, without changing its gameplay footprint.
const NAMES := ["TIDE BOOKS", "ASTRAL HOTEL", "NORTH QUAY", "ORIEL", "LUNA CINEMA", "ARC RECORDS", "SOLSTICE"]
var cube := BoxMesh.new()
var finishes: Array[Material] = []


func setup(stone: Material, alloy: Material, bronze: Material) -> void:
	finishes = [
		stone, alloy, bronze, _finish("8eaab0", .18, .0),
		_finish("e4ceb1", .67, .03), _finish("394d41", .82, .04),
		_finish("be9b76", .87, .0), _finish("6a3f2b", .74, .03),
		_finish("3b7271", .73, .0), _finish("9c442b", .79, .02),
		_finish("8a734d", .78, .04), _finish("161f26", .62, .12)
	]
	# Actual shallow shop display volumes sit behind lightly tinted, smooth
	# dielectric glazing. No screen-color sampling or fake rendered scene.
	var glass := finishes[3] as StandardMaterial3D
	glass.metallic_specular = .64
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.55,.68,.71,.19)
	glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var lamp := finishes[4] as StandardMaterial3D
	lamp.emission_enabled = true
	lamp.emission = Color("ffd8a6")
	lamp.emission_energy_multiplier = .42


func _finish(hex: String, rough: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metallic
	return m


func _part(parts: Array, material: int, p: Vector3, size: Vector3) -> void:
	parts[material].append(Transform3D(Basis.from_scale(size), p))


func set_daylight(day: bool) -> void:
	(finishes[4] as StandardMaterial3D).emission_energy_multiplier = .035 if day else .42


func dress(parent: Node3D, w: float, d: float, h: float, facing: float, serial: int, heritage := false) -> void:
	var parts := [[], [], [], [], [], [], [], [], [], [], [], []]
	var wall := facing * w * .5
	var bays := 7
	var pitch := (d - 1.15) / bays
	var canopy := [5,9,8][posmod(serial,3)] as int
	var sill := 5.35
	# A real setback: the glazed door sits between projecting piers, transoms
	# and a shallow stone plinth, not painted on a uniformly flat face.
	_part(parts, 0, Vector3(wall + facing * .18, .23, 0), Vector3(.46, .46, d-.4))
	# Build a display volume outside the original collision wall; the
	# photographed facade above remains independent of this cabinet.
	_part(parts, 6, Vector3(wall + facing * .055, 2.58, 0), Vector3(.17, 4.74, d-.45))
	_part(parts, 0, Vector3(wall + facing * .61, .32,0),Vector3(1.25,.21,d-.35))
	for end in [-1.,1.]:
		# Milk-glass entrance sconces with a brass cap and mounting plate.
		var door_edge: float = end * (pitch * .48)
		_part(parts, 2, Vector3(wall + facing * .56, 2.63, door_edge), Vector3(.24, .56, .19))
		_part(parts, 4, Vector3(wall + facing * .70, 2.64, door_edge), Vector3(.18, .34, .14))
	for j in bays:
		var z := -d * .5 + .575 + (j + .5) * pitch
		var is_door := j == 3
		# Six actual room-interior layers: back wall, shelf, display objects,
		# mullion, transoms and window plane.
		_part(parts, 7, Vector3(wall + facing * .22,.67,z),Vector3(.40,.55,pitch-.27))
		if not is_door:
			if posmod(serial,3) == 0:
				for shelf in 3:
					var sy := 1.06 + shelf*.80
					_part(parts, 7, Vector3(wall + facing * .27,sy,z), Vector3(.43,.09,pitch-.3))
					for k in 9:
						var book_z := z + (k-4)*(pitch-.4)/9.
						var bh: float = .22 + .19*abs(sin(float(k*5+shelf*3+serial)))
						_part(parts, 8+posmod(k+shelf+serial,3), Vector3(wall+facing*.29,sy+bh*.5+.045,book_z),Vector3(.34,bh,.07+abs(cos(k))* .048))
			elif posmod(serial,3) == 1:
				_part(parts,11,Vector3(wall+facing*.26,2.1,z),Vector3(.12,1.78,pitch*.79))
				_part(parts,9,Vector3(wall+facing*.34,2.1,z),Vector3(.08,1.56,pitch*.69))
				_part(parts,4,Vector3(wall+facing*.40,2.46,z),Vector3(.08,.12,pitch*.48))
				_part(parts,4,Vector3(wall+facing*.40,1.96,z),Vector3(.08,.075,pitch*.39))
			else:
				for k in 3:
					var zz := z+(k-1)*pitch*.28
					_part(parts,7,Vector3(wall+facing*.43,.87,zz),Vector3(.49,.09,.66))
					_part(parts,7,Vector3(wall+facing*.43,.52,zz),Vector3(.11,.68,.11))
					_part(parts,5,Vector3(wall+facing*.34,.97,zz),Vector3(.15,.16,.15))
					_part(parts,4,Vector3(wall+facing*.34,1.07,zz),Vector3(.11,.05,.11))
		_part(parts,4,Vector3(wall+facing*.43,3.94,z),Vector3(.36,.09,pitch*.64))
		_part(parts, 3, Vector3(wall + facing * .88, 2.23, z), Vector3(.038, 3.64, pitch-.19))
		_part(parts, 0, Vector3(wall + facing * .61, 2.38, z-pitch*.5), Vector3(1.19, 4.5, .23))
		_part(parts, 2, Vector3(wall + facing * .91, 3.07, z), Vector3(.10, .115, pitch-.14))
		_part(parts, 2, Vector3(wall + facing * .91, 2.17, z), Vector3(.09, 3.62, .066))
		if is_door:
			for sign_ in [-1., 1.]:
				_part(parts, 2, Vector3(wall + facing * .99, 1.38, z + sign_*.22), Vector3(.085, .67, .065))
		else:
			_part(parts, 0, Vector3(wall + facing * .30, .53, z), Vector3(.80, .19, pitch-.09))
	if posmod(serial,3) == 0:
		for j in 7:
			var z := (j-3)*pitch
			parts[canopy].append(Transform3D(Basis(Vector3.FORWARD,-facing*.13).scaled_local(Vector3(1.74,.16,pitch-.06)), Vector3(wall+facing*.88,4.31,z)))
	else:
		_part(parts, canopy, Vector3(wall + facing * .72, 4.28, 0), Vector3(1.82, .24, d-.19))
	_part(parts, 2, Vector3(wall + facing * 1.37, 4.25, 0), Vector3(.15, .28, d-.15))
	_part(parts, 1, Vector3(wall + facing * .25, 4.78, 0), Vector3(.55, .8, d-.30))
	_part(parts, 2, Vector3(wall + facing * .34, 5.23, 0), Vector3(.8, .095, d-.22))
	# Stepped corner piers, limestone stringcourses, handrails and bay brackets
	# have a silhouette and cast contact shadows when passing at street level.
	var floors := maxi(1, int(floor((h-sill)/3.65)))
	for level in (0 if heritage else floors):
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
		if i in [2,3,4,6,7,8,9,10,11]:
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
