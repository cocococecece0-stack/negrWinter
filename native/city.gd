extends Node3D
const UP = Vector3.UP
var batches = {}
var solids = []
var rim = preload("unified/rim.gd").new()
var scans = {}
var facades = ShaderMaterial.new()
var pavement = ShaderMaterial.new()
var streetscape = preload("res://native/streetscape.gd").new()
var woodlands = preload("res://native/woodlands.gd").new()
var frontage = preload("res://native/terrace_fronts.gd").new()
const SCAN_NAMES = ["fire_hydrant", "painted_wooden_bench", "metal_trash_can", "coast_rocks_03", "concrete_road_barrier"]
var metal
var pale
var dark
var flame
var aqua
var relic
var clock
var rng = RandomNumberGenerator.new()
var towers = []
var sites = [
	Vector3(-84, 0, -810), Vector3(806, 0, -120), Vector3(-818, 0, 178), Vector3(102, 0, 826)
]
var gates = [
	Vector3(0, 58, 80),
	Vector3(174, 79, -103),
	Vector3(-198, 96, 172),
	Vector3(316, 120, 320),
	Vector3(-430, 107, -285),
	Vector3(248, 83, -425)
]
var portals = []
var ruins = []
var rotors = []


func texture(id, suffix):
	if id in ["white_sandstone_bricks","cobblestone_floor_03"] and suffix in ["diff","nor_gl","arm"]:
		return load("res://assets/detail/%s_%s_2k.jpg" % [id, suffix])
	return load("res://assets/" + id + "_" + suffix + "_1k.jpg")


func mat(color, shine = 0., energy = 0.):
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.metallic = shine
	m.roughness = .68 - .42 * shine
	if energy > 0:
		m.emission_enabled = true
		m.emission = Color(color)
		m.emission_energy_multiplier = energy
	return m


func masonry(id, tint, scale_uv):
	var m = mat(tint)
	m.albedo_texture = texture(id, "diff")
	m.normal_enabled = true
	m.normal_texture = texture(id, "nor_gl")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func piece(mesh, material, p, parent = self):
	var m = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	parent.add_child(m)
	m.position = p
	return m


func box(p, size, material, parent = self):
	var b = BoxMesh.new()
	b.size = size
	return piece(b, material, p, parent)


func stamp(p, s, material, angle = 0., axis = Vector3.UP):
	# Godot culls a MultiMesh as a whole. Avoid submitting far-away groves,
	# roofs and entire districts just because one lantern is visible.
	var cell := Vector2i(floori(p.x / 192.), floori(p.z / 192.))
	if not batches.has(cell):
		batches[cell] = {}
	var bucket: Dictionary = batches[cell]
	if not bucket.has(material):
		bucket[material] = []
	bucket[material].append(Transform3D(Basis(axis, angle).scaled_local(s), p))


func flush():
	for cell in batches:
		var bin_group: Dictionary = batches[cell]
		for m in bin_group:
			var multi = MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = m.get_meta("shape") if m.has_meta("shape") else frontage.cube
			var units: Array = bin_group[m]
			multi.instance_count = units.size()
			for j in multi.instance_count:
				multi.set_instance_transform(j, units[j])
			var obj = MultiMeshInstance3D.new()
			obj.multimesh = multi
			obj.material_override = m
			add_child(obj)
	batches.clear()


func hoop(p, r, color, parent = self, thick = .115):
	var t = TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 64
	t.ring_segments = 8
	var mesh = piece(t, color, p, parent)
	mesh.rotation.x = PI / 2
	return mesh


func load_scans():
	# The editor builds a mesh, tangents and distance LODs once. No base64,
	# JSON parsing or CPU geometry/tangent generation on the player's phone.
	for id in SCAN_NAMES:
		var packed: PackedScene = load("res://assets/scans/%s.glb" % id)
		var source = packed.instantiate()
		var instance: MeshInstance3D = source if source is MeshInstance3D else source.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh: ArrayMesh = instance.mesh
		var m = mat("ffffff")
		m.albedo_texture = texture(id, "diff")
		m.normal_enabled = true
		m.normal_texture = texture(id, "nor_gl")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = .78
		mesh.surface_set_material(0,m)
		scans[id] = mesh
		source.free()


func prop(id, p, s, yaw):
	var obj = piece(scans[id], null, p)
	obj.scale = s
	obj.rotation.y = yaw
	obj.visibility_range_end = 380 if id == "coast_rocks_03" else 85
	return obj


func lantern(x, z):
	streetscape.lamp(self,Vector3(x,.04,z),0. if x < 0 else PI)


func set_daylight(day: bool) -> void:
	streetscape.set_daylight(day)
	facades.set_shader_parameter("daylight",1. if day else 0.)
	frontage.set_daylight(day)


func building(x, z, h, w, d, breakable):
	var p = Vector3(x, 0, z)
	var root = Node3D.new()
	add_child(root)
	root.position = p
	var bounds = AABB(p - Vector3(w * .5, 0, d * .5), Vector3(w, h, d))
	solids.append([bounds, root])
	if breakable:
		towers.append(root)
	root.set_meta("bounds", bounds)
	var b = Vector3(w, h, d)
	if breakable:
		box(UP * h * .5, b, facades, root)
		var heritage: bool = x < 0 and absf(z) <= 62.
		frontage.dress(root, w, d, h, -signf(x), int(round(z/31.)) + (3 if x < 0 else 7),heritage)
		if heritage:
			streetscape.apartment(root,w,d,h,-signf(x),int(round(z/31.)))
	else:
		# Static blocks share spatially culled instancing; collision proxies and
		# traversal anchors retain their original positions, sizes and owners.
		stamp(p + UP * h * .5, b, facades)
	if not breakable:
		var crown = Vector3(w * .83, 2.5, d * .86)
		stamp(p + UP * (h + 1.2), crown, dark)
		stamp(p + UP * (h + 2.6), Vector3(crown.x, .17, crown.z), relic)
		for j in 3:
			stamp(p + UP * (h + 3.5) + Vector3((j - 1) * 4., 0, 0), Vector3(2.4, 2, 3), metal)
		if h > 63:
			stamp(p + UP * (h + 8), Vector3(.25, 12, .25), metal)
			stamp(p + UP * (h + 14), Vector3(.39, .59, .39), flame)
	if not breakable:
		return
	for y in [1., 5., h - .7, h]:
		box(UP * y, Vector3(w + .56, .38, d + .56), pale, root)
	for side in [-1, 1]:
		for k in [-1, 1]:
			box(Vector3(side * w / 2., h * .5, k * d / 2.), Vector3(.62, h, .62), dark, root)
	box(UP * (h + 1.5), Vector3(w * .73, 3, d * .68), dark, root)
	box(UP * (h + 3.1), Vector3(w * .75, .18, d * .71), metal, root)
	for j in 3:
		box(Vector3((j - 1) * w * .17, h + 3.85, 0), Vector3(1.85, 1.5, 2.5), pale, root)


func shatter(root):
	if not root.visible:
		return
	root.hide()
	var b: AABB = root.get_meta("bounds")
	var parts = []
	for y in 9:
		for x in 4:
			for z in 4:
				if x in [1, 2] and z in [1, 2]:
					continue
				var size = b.size / Vector3(4, 9, 4)
				var p = b.position + size * Vector3(x + .5, y + .5, z + .5)
				var q = box(p, size * .972, facades if (x + y) % 3 else pale)
				var drift = Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
				parts.append(
					[
						q,
						p,
						Vector3(p.x, .47, p.z) + drift,
						Vector3(rng.randf(), rng.randf(), rng.randf()) * 4,
						y * .055 + rng.randf() * .18
					]
				)
	ruins.append([root, parts, 0., 1.])


func restore():
	for event in ruins:
		event[3] = -1.


func _process(dt):
	for g in rotors:
		g.rotate_y(dt * .24)
	for event in ruins.duplicate():
		if event[2] >= 3.6 and event[3] > 0:
			continue
		event[2] += dt * event[3]
		for a in event[1]:
			var u = clampf((event[2] - a[4]) / 2.8, 0, 1)
			a[0].position = a[1].lerp(a[2], u * u) + UP * (sin(u * PI) * 1.1)
			a[0].rotation = a[3] * u
			a[0].scale = Vector3.ONE * (1. - .77 * u * u)
		if event[2] <= 0.:
			for a in event[1]:
				a[0].queue_free()
			event[0].show()
			ruins.erase(event)


func _ready():
	rng.seed = 18422
	facades.shader = load("res://native/facade.gdshader")
	facades.set_shader_parameter("stone", texture("white_sandstone_bricks", "diff"))
	facades.set_shader_parameter("relief", texture("white_sandstone_bricks", "nor_gl"))
	facades.set_shader_parameter("stone_arm", texture("white_sandstone_bricks", "arm"))
	facades.set_shader_parameter("brick",load("res://assets/environment/redbrick.jpg"))
	facades.set_shader_parameter("brick_normal",load("res://assets/environment/redbrick_normal.jpg"))
	facades.set_shader_parameter("brick_rough",load("res://assets/environment/redbrick_rough.jpg"))
	facades.set_shader_parameter("plaster",texture("grey_plaster","diff"))
	facades.set_shader_parameter("plaster_normal",texture("grey_plaster","nor_gl"))
	pavement.shader = load("res://native/stone.gdshader")
	for a in [["rock", "diff"], ["relief", "nor_gl"], ["grain", "arm"]]:
		pavement.set_shader_parameter(a[0], texture("cobblestone_floor_03", a[1]))
	metal = masonry("blue_metal_plate", "f5bd67", .62)
	metal.metallic = .78
	metal.roughness_texture = texture("blue_metal_plate", "rough")
	pale = masonry("white_sandstone_bricks", "b4bdce", .24)
	pale.roughness = .9
	pale.roughness_texture = texture("white_sandstone_bricks", "arm")
	pale.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	pale.ao_enabled = true
	pale.ao_texture = pale.roughness_texture
	dark = masonry("cracked_concrete_wall", "586478", .24)
	flame = mat("ffb54e", .2, 4.5)
	aqua = mat("43ece7", .2, 3.3)
	relic = mat("be843f", .78)
	frontage.setup(pale, dark, relic)
	woodlands.setup(self)
	streetscape.setup()
	load_scans()
	var road = masonry("asphalt_02", "87939d", .27)
	road.roughness_texture = texture("asphalt_02", "rough")
	road.roughness = .94
	box(Vector3(0, -.53, 0), Vector3(2160, 1, 2160), road)
	box(Vector3(0, -.25, 0), Vector3(32, .5, 340), pavement)
	var sidewalk: StandardMaterial3D = masonry("concrete_tile_facade", "c7c1b5", .54)
	sidewalk.roughness = .82
	for side in [-1., 1.]:
		box(Vector3(side * 12.3, .016, 0), Vector3(7.4,.077,340),sidewalk)
		stamp(Vector3(side * 8.5,.068,0),Vector3(.36,.15,340),pale)
		for j in range(-8,9):
			if posmod(j,2) == 1:
				var planter := Vector3(side*11.2,.071,j*14.+.5)
				box(planter+Vector3.UP*.085,Vector3(2.4,.17,2.65),woodlands.ground)
				for edge in [-1.,1.]:
					stamp(planter+Vector3(edge*1.2,.17,0),Vector3(.19,.35,2.82),pale)
					stamp(planter+Vector3(0,.17,edge*1.32),Vector3(2.6,.35,.19),pale)
				woodlands.tree(planter+Vector3.UP*.17,7.2+sin(j*1.4)*1.8,true,false,j%3==0)
				for f in range(3):
					woodlands.grass(planter+Vector3.UP*.17+Vector3((f-1)*.61,0,-.6),9,.43)
	for side in [-1, 1]:
		for x in [5.8, 6.12, 8.5, 10.]:
			stamp(Vector3(x * side, .012, 0), Vector3(.062, .025, 340), relic)
		for j in range(-8, 9):
			lantern(side * 7.7, 14 * j)
			if j % 2 == 0:
				prop(
					"painted_wooden_bench",
					Vector3(8.7 * side, 0, 14 * j + 3),
					Vector3(1.38, 1, 1),
					-side * PI / 2
				)
				prop("metal_trash_can", Vector3(9.3 * side, 0, 14 * j + 5), Vector3.ONE, 0)
			else:
				prop("fire_hydrant", Vector3(7.6 * side, 0, 14 * j + 5), Vector3.ONE, 0)
		for j in range(-2, 3):
			if posmod(j + int(side),2) == 0:
				streetscape.cafe(self,Vector3(side*13.65,.074,31.*j+6.),PI*.5)
				streetscape.cafe(self,Vector3(side*13.65,.074,31.*j+8.4),PI*.60)
		for j in range(-3, 4):
			building(
				side * 25,
				j * 31,
				rng.randf_range(10, 21) if j <= 0 else rng.randf_range(18, 32),
				18.,
				23.,
				true
			)
	for x in range(-8, 9):
		for z in range(-8, 9):
			if abs(x) <= 1 and abs(z) < 5:
				continue
			var h = rng.randf_range(16, 85)
			for gate in gates:
				if abs(x * 49 - gate.x) < 35 and abs(z * 49 - gate.z) < 35:
					h = minf(h, gate.y - 22)
			if abs(x) <= 1 and z < 0:
				h *= .42
			building(x * 49, z * 49, h, rng.randf_range(22, 36), rng.randf_range(21, 35), false)
	clock = load("res://native/spire.gd").new()
	add_child(clock)
	clock.position = Vector3(0, 0, -60)
	clock.set_meta("bounds", AABB(Vector3(-9, 0, -69), Vector3(18, 43, 18)))
	solids.append([clock.get_meta("bounds"), clock])
	for i in 230:
		var theta = rng.randf() * TAU
		var rad = rng.randf_range(446, 1100)
		var p = Vector3(cos(theta) * rad, 0, sin(theta) * rad)
		var skip = false
		for site in sites:
			if p.distance_to(site) < 100:
				skip = true
		if skip:
			continue
		var height = rng.randf_range(6, 64)
		var rock = prop(
			"coast_rocks_03",
			p - Vector3.UP * height * .13,
			Vector3(rng.randf_range(1, 4), height * .31, 2.2),
			theta
		)
		rock.visibility_range_end = 1650
		rim.register(rock)
		var bounds = rock.transform * rock.get_aabb()
		rock.set_meta("relief",true)
		solids.append([bounds, rock])
	for j in sites.size():
		var p = sites[j]
		var stone = [pale, metal, dark, relic][j]
		var band = mat(["4580bb", "bf4414", "15867d", "c07621"][j], .35, .76)
		for k in 24:
			var angle = k * TAU / 24
			var h = 7. + abs(sin(angle * (j + 2))) * 24
			var pos = p + Vector3(sin(angle), 0, cos(angle)) * 37
			if k in [0, 1, 23]:
				continue
			stamp(pos + UP * h * .5, Vector3(3, h, 3), stone, angle)
			stamp(pos + UP * h, Vector3(3.2, .46, 3.2), aqua if j % 2 == 0 else flame, angle)
			solids.append([AABB(pos - Vector3(1.5, 0, 1.5), Vector3(3, h, 3)), self])
		if j==1: continue # The articulated sentinel and ribs occupy this clearance.
		for k in 4:
			var ring = hoop(p + UP * 20, 10 + k * 2, band if k % 2 else relic, self, .17)
			ring.rotation.z = k * .73
			rotors.append(ring)
	for p in gates:
		var rock = prop("coast_rocks_03", p - UP * 4, Vector3(.78, 1.03, .60), .5)
		rock.visibility_range_end = 0
		box(p - UP * .45, Vector3(19, .9, 19), dark)
		solids.append([AABB(p - Vector3(9.5, 4, 9.5), Vector3(19, 4, 19)), self])
		portals.append(box(p+Vector3(0,.037,2.1),Vector3(1.47,.065,.24),aqua))
		for j in 8:
			var a = j * PI / 4
			stamp(p + Vector3(sin(a) * 8, 2, cos(a) * 8), Vector3(.5, 4, .5), relic, a)
	wilderness()
	# Street microgeometry joins existing spatial MultiMesh batches.
	preload("res://native/city_detail.gd").new().populate(self)
	woodlands.finish()
	flush()


# Draw the outlying groves in a handful of instanced batches.
func wilderness():
	var shore = ShaderMaterial.new()
	shore.shader = load("res://native/shore.gdshader")
	shore.set_shader_parameter("rock", texture("coast_rocks_03", "diff"))
	shore.set_shader_parameter("sand", texture("grey_plaster", "diff"))
	shore.set_shader_parameter("normals", texture("coast_rocks_03", "nor_gl"))
	shore.set_shader_parameter("ground_color",load("res://assets/environment/forest_ground.jpg"))
	shore.set_shader_parameter("ground_normal",load("res://assets/environment/forest_ground_normal.jpg"))
	rim.apron(self,shore)
	for side in [-1, 1]:
		box(Vector3(0, -.514, 750 * side), Vector3(2160, 1, 660), shore)
		box(Vector3(750 * side, -.514, 0), Vector3(660, 1, 840), shore)
	# Forest soil and dry river terraces use photographed deposits, not flat
	# colored concrete. Never move the original gameplay surface or collision.
	var grove_tint = mat("547473",.04)
	var gold = mat("b78548",.39)
	var forest := RandomNumberGenerator.new()
	forest.seed = 812
	for j in 1480:
		var center := Vector3(forest.randf_range(-1060,1060), -.009, forest.randf_range(-1060,1060))
		if maxf(abs(center.x),abs(center.z)) < 454:
			continue
		var avoid := false
		for site in sites:
			if center.distance_to(site) < 66:
				avoid = true
		if avoid:
			continue
		var h := forest.randf_range(5.5,19.)
		woodlands.tree(center,h,center.z > -490,center.z < -540,center.z>540)
		if j % 4 == 0 and center.z > -550:
			woodlands.grass(center,16,4.4)
	for j in 4:
		var p = sites[j]
		var tint = [aqua, flame, grove_tint, gold][j]
		for k in 20:
			var a = k * TAU / 20
			var v = Vector3(sin(a), 0, cos(a))
			var side = v.cross(UP)
			var pos = p + v * 48
			if j == 0:
				for f in [-1, 1]:
					stamp(pos + UP * 18 + side * f * 2, Vector3(.8, 36, .8), pale, a)
					stamp(pos + UP * 36 + side * f * 1.1, Vector3(.42, 5, .42), aqua, .48 * f, v)
			elif j == 1:
				# Structural piers bridge the five lit courses. Leave a real
				# southern entrance aligned with the inner colonnade.
				if k==0: continue
				stamp(pos+UP*19.5,Vector3(6.95,39.,5.42),metal,a)
				solids.append([AABB(pos-Vector3(3.72,0,3.3),Vector3(7.44,40.,6.6)),self])
				for f in range(5):
					stamp(pos + UP * (5 + 8 * f), Vector3(8, 5, 6), dark, a)
					stamp(pos + UP * (8 + 8 * f), Vector3(8, .5, 6), flame, a)
			elif j == 2:
				# Immense living branches frame the original observatory
				# without a sphere canopy or stacked trunk blocks.
				woodlands.tree(pos,forest.randf_range(23.,33.),true)
				woodlands.grass(pos,52,6.2)
				woodlands.tree(pos+side*6.5-v*4.5,forest.randf_range(7.,13.),true)
				# Weathered stone walkways with step edges and patchy verge.
				var path = pos - v*11.
				stamp(path+UP*.026,Vector3(5.,.074,13.),woodlands.ground,a)
				for edge in [-1.,1.]:
					stamp(path+UP*.083+side*edge*2.58,Vector3(.34,.18,13.2),pale,a)
			else:
				stamp(pos + UP * 14, Vector3(1, 28, 1), relic, a)
				stamp(pos + UP * 30, Vector3(3., 3., 3.), tint, .76, v)
		for n in 3:
			var h = hoop(p + UP * .064, 24 + n * 2, tint, self, .13)
			h.rotation.x = 0
