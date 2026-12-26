extends Node3D
## The four faces of the Astrarium share one movement. At the moment of
## reversal every gear keeps its phase and the minute hands accelerate back.
var rewind: bool = false
var _time := 0.0
var _velocity := 1.0
var _parts := {}
var _meshes := {}
var _finishes := {}
var _axes := []

const ID := Basis.IDENTITY
const H := 22.0
const FACE := Vector3(0, H, 5.3)


func _ready():
	name = "Astrarium"
	_finish("slate", "5e6a7a", .06, .68, 0, "white_sandstone_bricks")
	_finish("marble", "ced7d8", .1, .44, 0, "grey_plaster")
	_finish("verdigris", "839e9a", .52, .35, 0, "blue_metal_plate")
	_finish("ink", "122036", .28, .36)
	_finish("brass", "b47640", .66, .32, .045)
	_finish("gold", "ffbe63", .5, .22, .38)
	_finish("filament", "ffbe55", .16, .2, 2.15)
	_finish("ice", "52e4f2", .14, .28, 1.65)
	_finish("glass", "184662", .21, .29, .38)
	_meshes.box = BoxMesh.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 14
	ball.rings = 8
	_meshes.ball = ball
	for spec in [["oct", 8, .5], ["cap", 8, .24], ["needle", 8, 0.0], ["disk", 80, .5]]:
		var m := CylinderMesh.new()
		m.radial_segments = spec[1]
		m.top_radius = spec[2]
		m.bottom_radius = .5
		m.height = 1
		m.rings = 1
		_meshes[spec[0]] = m
	var hoop := TorusMesh.new()
	hoop.inner_radius = .982
	hoop.outer_radius = 1.018
	hoop.rings = 96
	hoop.ring_segments = 6
	_meshes.hoop = hoop
	_hall()
	_crown()
	for q in 4:
		var side := Basis(Vector3.UP, q * PI / 2)
		_pier(side)
		_gate(side)
		_clock(side)
	_flush()
	_meshes.clear()
	_finishes.clear()


func _finish(
	key: String, tint: String, metal: float, rough: float, glow: float = 0.0, texture: String = ""
):
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = rough
	m.metallic = metal
	if glow > 0:
		m.emission_enabled = true
		m.emission = Color(tint)
		m.emission_energy_multiplier = glow
	if texture != "":
		m.albedo_texture = load("res://assets/" + texture + "_diff_1k.jpg")
		m.normal_texture = load("res://assets/" + texture + "_nor_gl_1k.jpg")
		var rough_map := "res://assets/" + texture + "_rough_1k.jpg"
		if ResourceLoader.exists(rough_map):
			m.roughness_texture = load(rough_map)
			m.roughness = minf(1.0, rough * 1.35)
		m.normal_enabled = true
		m.normal_scale = 1.18
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * (.26 if texture == "white_sandstone_bricks" else .42)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_finishes[key] = m


# All parts sharing a material, primitive and pivot become one draw call.
func _add(
	shape: String, finish: String, p: Vector3, size: Vector3, rot: Basis = ID, pivot: Node3D = self
):
	var key := "%s/%s/%s" % [pivot.get_instance_id(), shape, finish]
	if not _parts.has(key):
		_parts[key] = [pivot, shape, finish, []]
	_parts[key][3].append(Transform3D(rot.scaled_local(size), p))


func _flush():
	for g in _parts.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[g[1]]
		mm.instance_count = g[3].size()
		for idx in mm.instance_count:
			mm.set_instance_transform(idx, g[3][idx])
		var mesh := MultiMeshInstance3D.new()
		mesh.multimesh = mm
		mesh.material_override = _finishes[g[2]]
		if g[2] in ["filament", "ice", "glass"] or g[1] == "hoop":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g[0].add_child(mesh)
	_parts.clear()


func _pivot(p: Vector3, basis: Basis, axis: Vector3, speed: float) -> Node3D:
	var node := Node3D.new()
	node.transform = Transform3D(basis, p)
	add_child(node)
	_axes.append([node, basis, axis, speed])
	return node


func _process(delta: float):
	_velocity = move_toward(_velocity, -21.0 if rewind else 1.0, delta * 52)
	_time += delta * _velocity
	for unit in _axes:
		unit[0].basis = unit[1] * Basis(unit[2], unit[3] * _time)


func _hall():
	_add("box", "slate", Vector3(0, 13.4, 0), Vector3(9.6, 26.8, 9.6))
	for row in [
		[.14, .28, 17.8, "slate"],
		[.4, .26, 16.9, "slate"],
		[.64, .22, 15.9, "marble"],
		[.85, .2, 14.8, "slate"]
	]:
		_add(
			"oct",
			row[3],
			Vector3(0, row[0], 0),
			Vector3(row[2], row[1], row[2]),
			Basis(Vector3.UP, PI / 8)
		)
	for row in [
		[1.2, .8, 11.3, "slate"],
		[1.73, .21, 11.6, "brass"],
		[2.18, .7, 10.7, "slate"],
		[12.45, .36, 10.4, "brass"],
		[13, .8, 10.7, "slate"],
		[13.46, .08, 10.8, "filament"],
		[13.7, .4, 10.9, "brass"],
		[14.58, 1.4, 10.1, "verdigris"],
		[15.31, .1, 10.6, "gold"],
		[15.83, .9, 10.85, "slate"],
		[16.45, .34, 11.1, "brass"],
		[27, .55, 10.4, "slate"],
		[27.38, .22, 10.55, "gold"],
		[27.65, .32, 10.25, "brass"]
	]:
		_add("box", row[3], Vector3(0, row[0], 0), Vector3(row[2], row[1], row[2]))
	for n in 48:
		var b := Basis(Vector3.UP, TAU * n / 48)
		_add("box", "gold", b * Vector3(0, 1.15, 6.9), Vector3(.19, .44, .25), b)


func _pier(b: Basis):
	var p := b * Vector3(4.84, 0, 4.84)
	var rot := b * Basis(Vector3.UP, PI / 8)
	for spec in [
		["oct", "slate", 1.7, 2.35, 2.92],
		["cap", "slate", 3.68, 1.84, 2.9],
		["oct", "brass", 4.55, .19, 2.1],
		["oct", "slate", 12.08, 15.1, 1.87],
		["oct", "verdigris", 22.72, 6.3, 1.36],
		["oct", "brass", 25.9, .36, 1.92],
		["oct", "ice", 26.98, 2, .88],
		["oct", "brass", 28.06, .24, 1.71],
		["needle", "verdigris", 30.18, 4, 1.76],
		["needle", "gold", 32.42, 2.34, .25]
	]:
		_add(spec[0], spec[1], p + Vector3.UP * spec[2], Vector3(spec[4], spec[3], spec[4]), rot)
	for y in [5.2, 12.45, 13.45, 17.2, 19.4, 19.8, 23.8, 24.15]:
		var r := 2.14 if y < 20 else 1.68
		_add("oct", "brass", p + Vector3.UP * y, Vector3(r, .23, r), rot)
		_add("oct", "gold", p + Vector3.UP * (y + .15), Vector3(r, .055, r), rot)
	for j in 8:
		var a := rot * Basis(Vector3.UP, j * PI / 4)
		_add("box", "marble", p + a * Vector3(0, 12, .93), Vector3(.16, 14.8, .19), a)
		_add("box", "brass", p + a * Vector3(0, 26.95, .58), Vector3(.09, 2, .11), a)
		_add("box", "gold", p + a * Vector3(0, 21.98, .69), Vector3(.08, 4.1, .1), a)
		_add("needle", "gold", p + a * Vector3(0, 28.83, .76), Vector3(.13, 1.54, .13), a)
	for side in [-1, 1]:
		var face := b * Basis(Vector3.UP, 0 if side == 1 else PI / 2)
		_add("box", "slate", p + face * Vector3(0, 6.3, 1.17), Vector3(.84, 10.86, .95), face)
		_add("box", "gold", p + face * Vector3(0, 6.9, 1.66), Vector3(.09, 8.35, .1), face)
		_add("cap", "brass", p + face * Vector3(0, 12.37, 1.17), Vector3(1.16, 1.5, 1.16), rot)
		_add("needle", "gold", p + face * Vector3(0, 14.2, 1.17), Vector3(.55, 2.18, .55), rot)


func _gate(b: Basis):
	_add("box", "ink", b * Vector3(0, 6.25, 4.89), Vector3(4.8, 10.8, .36), b)
	for j in range(-4, 5):
		var ht := 9.4 - absi(j) * .67
		_add("box", "glass", b * Vector3(j * .48, 1 + ht * .5, 5.09), Vector3(.41, ht, .1), b)
		_add("box", "brass", b * Vector3(j * .48, 1 + ht * .5, 5.18), Vector3(.055, ht, .1), b)
		_add("box", "ice", b * Vector3(j * .48, ht + .56, 5.21), Vector3(.08, 1.4, .07), b)
	for side in [-1, 1]:
		for j in 3:
			var pos := 2.34 + j * .5
			_add("box", "marble", b * Vector3(side * pos, 6.45, 5.12), Vector3(.35, 10.8, .67), b)
			_add("box", "brass", b * Vector3(side * pos, 6.92, 5.47), Vector3(.18, 9.6, .1), b)
			_add("box", "gold", b * Vector3(side * pos, 7.68, 5.55), Vector3(.055, 7.82, .09), b)
			_add("box", "brass", b * Vector3(side * pos, 11.77, 5.3), Vector3(.48, .83, .75), b)
			_add(
				"box",
				"gold",
				b * Vector3(side * 1.16, 9.42 + j * .52, 5.39),
				Vector3(.16, 3.88, .21),
				b * Basis(Vector3.BACK, side * .655)
			)
		for j in 5:
			var x: float = side * (.44 + .89 * j)
			_add("box", "ink", b * Vector3(x, 14.62, 5.12), Vector3(.71, 1.08, .2), b)
			_add("box", "filament", b * Vector3(x, 14.62, 5.28), Vector3(.18, .73, .11), b)
			_add("box", "brass", b * Vector3(x, 15.88, 5.5), Vector3(.25, .85, .19), b)
		_add(
			"box",
			"ice",
			b * Vector3(side * .74, 5.96, 5.41),
			Vector3(.066, 2.47, .16),
			b * Basis(Vector3.BACK, side * .647)
		)
		_add(
			"box",
			"ice",
			b * Vector3(side * .74, 4.02, 5.41),
			Vector3(.066, 2.47, .16),
			b * Basis(Vector3.BACK, -side * .647)
		)
	_add("ball", "filament", b * Vector3(0, 5, 5.45), Vector3(.44, .76, .42))


func _clock(b: Basis):
	var center := b * FACE
	var upright := Basis(Vector3.RIGHT, PI * .5)
	for spec in [
		["brass", 11.9, -.3, 1.17],
		["ink", 11.48, .28, .32],
		["verdigris", 7.48, .5, .18],
		["ink", 7.08, .62, .16]
	]:
		_add(
			"disk",
			spec[0],
			center + b * Vector3(0, 0, spec[2]),
			Vector3(spec[1], spec[3], spec[1]),
			b * upright
		)
	for r in [5.86, 5.66, 5.2, 4.98, 3.78, 3.58, 2.7, 1.45, .67]:
		_add(
			"hoop",
			"filament" if r in [5.66, 3.58] else "gold",
			center + b * Vector3(0, 0, .73),
			Vector3.ONE * r,
			b * upright
		)
	for j in 60:
		var a := b * Basis(Vector3.BACK, -TAU * j / 60)
		_add(
			"box",
			"gold",
			center + a * Vector3(0, 5.36, .69),
			Vector3(.1, .32 if j % 5 == 0 else .16, .09),
			a
		)
		_add("box", "brass", center + a * Vector3(0, 3.16, .72), Vector3(.09, .68, .16), a)
	for j in 12:
		var a := b * Basis(Vector3.BACK, -TAU * j / 12)
		_add("ball", "ice", center + a * Vector3(0, 5.87, .84), Vector3.ONE * .24)
		_add("box", "gold", center + a * Vector3(0, 1.87, .8), Vector3(.1, 1.48, .1), a)
		var roman: String = [
			"XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"
		][j]
		var width := 0.0
		for ch in roman:
			width += .26 if ch == "I" else .63
		var x := -.5 * width
		for ch in roman:
			if ch == "I":
				_add(
					"box",
					"filament",
					center + a * Vector3(x + .13, 4.36, .64),
					Vector3(.11, .86, .13),
					a
				)
				x += .26
			else:
				for s in [-1, 1]:
					var dx: float = .12 * s if ch == "V" else 0.0
					_add(
						"box",
						"filament",
						center + a * Vector3(x + .315 + dx, 4.36, .64),
						Vector3(.1, .91, .12),
						a * Basis(Vector3.BACK, -s * (.286 if ch == "V" else .49))
					)
				x += .63
	for j in 24:
		var a := b * Basis(Vector3.BACK, -TAU * (j + .5) / 24)
		_add(
			"box",
			"gold",
			center + a * Vector3(0, 2.94, .85),
			Vector3(.15, .15, .09),
			a * Basis(Vector3.BACK, PI / 4)
		)
		if j % 2 == 0:
			_add(
				"box",
				"ice",
				center + a * Vector3(0, 1.83, .88),
				Vector3(.145, .145, .1),
				a * Basis(Vector3.BACK, PI / 4)
			)
	var gear := _pivot(center + b * Vector3(0, 0, .98), b, Vector3.BACK, .081)
	for n in 48:
		var d := Basis(Vector3.BACK, n * TAU / 48)
		_add("box", "brass", d * Vector3(0, 2.53, 0), Vector3(.17, .5, .17), d, gear)
		if n % 8 == 0:
			_add("box", "brass", d * Vector3(0, 1.28, 0), Vector3(.21, 2.31, .11), d, gear)
			_add("ball", "ice", d * Vector3(0, 2.38, .12), Vector3.ONE * .18, d, gear)
	for idx in 2:
		var dial := _pivot(
			center + b * Vector3(0, 0, 1.24 + idx * .21),
			b * Basis(Vector3.BACK, .7243 if idx == 0 else 2.40855),
			Vector3.BACK,
			-.002 if idx == 0 else -.024
		)
		var length := 2.81 if idx == 0 else 4.31
		_add(
			"box",
			"filament",
			Vector3(0, length * .5 - .53, 0),
			Vector3(.27 if idx == 0 else .16, length + .6, .18),
			ID,
			dial
		)
		_add(
			"box",
			"filament",
			Vector3(0, length - .38, 0),
			Vector3(.46, .46, .1),
			Basis(Vector3.BACK, PI * .25),
			dial
		)
	_add("ball", "ice", center + b * Vector3(0, 0, 1.58), Vector3.ONE * .66)
	_add("hoop", "gold", center + b * Vector3(0, 0, 1.6), Vector3.ONE * .44, b * upright)


func _crown():
	for row in [
		["cap", "verdigris", 29.2, 3.1, 11.3],
		["oct", "brass", 30.72, .44, 6.12],
		["oct", "gold", 31.04, .19, 5.67],
		["oct", "ink", 32.75, 3.3, 4.55],
		["oct", "brass", 34.61, .42, 5.55],
		["oct", "gold", 34.89, .14, 5.7],
		["needle", "verdigris", 38.1, 6.3, 5.4],
		["needle", "gold", 41.4, 3.2, .43]
	]:
		_add(
			row[0],
			row[1],
			Vector3.UP * row[2],
			Vector3(row[4], row[3], row[4]),
			Basis(Vector3.UP, PI / 8)
		)
	for j in 16:
		var a := Basis(Vector3.UP, TAU * j / 16)
		if j % 2 == 0:
			var seam := a * Basis(Vector3.UP, PI / 8)
			_add(
				"box",
				"brass",
				seam * Vector3(0, 38.06, 1.36),
				Vector3(.078, 6.74, .088),
				seam * Basis(Vector3.RIGHT, -.406)
			)
			_add(
				"box",
				"gold",
				seam * Vector3(0, 39.88, .592),
				Vector3(.044, 2.7, .099),
				seam * Basis(Vector3.RIGHT, -.406)
			)
		_add("box", "gold", a * Vector3(0, 32.74, 2.35), Vector3(.14, 3.5, .16), a)
		_add("box", "ice", a * Vector3(0, 32.77, 2.32), Vector3(.37, 2.76, .09), a)
		_add(
			"box",
			"brass",
			a * Vector3(0, 29.2, 4.11),
			Vector3(.11, 4.28, .16),
			a * Basis(Vector3.RIGHT, -.734)
		)
		_add("needle", "gold", a * Vector3(0, 35.76, 2.63), Vector3(.28, 1.88, .28), a)
	for n in 3:
		var axis := _pivot(
			Vector3.UP * 32.8, Basis(Vector3.RIGHT, .28 + n * .59), Vector3.UP, .18 * (n + 1)
		)
		var radius := 6.74 - .74 * n
		_add("hoop", "filament" if n == 1 else "gold", Vector3.ZERO, Vector3.ONE * radius, ID, axis)
		for j in 36:
			var rot := Basis(Vector3.UP, TAU * j / 36)
			_add(
				"box",
				"gold",
				rot * Vector3(0, 0, radius),
				Vector3(.105, .16, .46 if j % 3 == 0 else .24),
				rot,
				axis
			)
		_add("ball", "ice", Vector3(0, 0, radius), Vector3.ONE * .7, ID, axis)
	_add("ball", "filament", Vector3.UP * 42.21, Vector3.ONE * .41)
