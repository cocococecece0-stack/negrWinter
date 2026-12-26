extends Node3D
## Orra, bearer of the tide. A single indexed mesh, animated along a common
## spine so the inlaid filaments, whiskers and gold seams stay on the skin.

const GOLD := Color(1, 0.60, 0.18)
const IVORY := Color(1, 0.86, 0.46)
const DARK := Color(0.016, 0.044, 0.135)
const SEA := Color(0.015, 0.32, 0.49)
const LUME := Color(0.29, 0.98, 1)
const PROFILE := [
	# Nose to tail: station, centre height, depth radius, beam radius.
	Vector4(-23.6, 0.03, 0.035, 0.05),
	Vector4(-23.1, 0.13, 1.12, 1.77),
	Vector4(-21.5, 0.24, 2.06, 2.79),
	Vector4(-19.7, 0.39, 2.75, 3.36),
	Vector4(-16.9, 0.62, 3.52, 3.93),
	Vector4(-13, 0.75, 4.08, 4.18),
	Vector4(-8.3, 0.44, 4.26, 4.04),
	Vector4(-3, 0.18, 3.86, 3.82),
	Vector4(3, 0.08, 3.17, 3.15),
	Vector4(9, 0, 2.29, 2.45),
	Vector4(15, -0.17, 1.45, 1.48),
	Vector4(21, -0.36, 0.91, 0.94),
	Vector4(25, -0.23, 0.57, 0.73),
	Vector4(27, 0, 0.035, 0.035)
]
enum { HIDE, FIN, PLATE, FILAMENT }

var _profile_slopes := PackedVector3Array()


var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _joints := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _skin := ShaderMaterial.new()
var _age := 0.0


func _surface(
	n: int,
	m: int,
	sample: Callable,
	paint: Variant,
	kind: int,
	flex := 0.0,
	whisker := 0.0,
	root_flex := 0.0
) -> void:
	var first := _verts.size()
	for i in n + 1:
		var u := float(i) / n
		for j in m + 1:
			var v := float(j) / m
			var c: Color = paint.call(u, v) if paint is Callable else paint
			c.a = whisker * u
			_verts.append(sample.call(u, v))
			_colors.append(c)
			_uv.append(Vector2(u, v))
			_joints.append(Vector2(lerpf(root_flex, flex, u), kind))
			if i and j:
				var k := _verts.size() - 1
				_indices.append_array(
					PackedInt32Array([k - m - 2, k - 1, k, k - m - 2, k, k - m - 1])
				)
	for i in n + 1:
		for j in m + 1:
			var k := first + i * (m + 1) + j
			var dx := _verts[k + (m + 1 if i < n else 0)] - _verts[k - (m + 1 if i > 0 else 0)]
			var dy := _verts[k + int(j < m)] - _verts[k - int(j > 0)]
			var normal := dx.cross(dy).normalized()
			_normals.append(normal if normal.length_squared() > 0.5 else Vector3.UP)


# Shape-preserving Hermite slopes: no angular stations in the silhouette
# and no negative profile radii / overshoots at the nose or narrow tail.
func _profile_axes(p: Vector4) -> Vector3:
	return Vector3(p.y,p.z,p.w)


func _prepare_profile() -> void:
	for i in PROFILE.size():
		var prev: Vector4 = PROFILE[maxi(i-1,0)]
		var cur: Vector4 = PROFILE[i]
		var next: Vector4 = PROFILE[mini(i+1,PROFILE.size()-1)]
		var h0 := maxf(.0001,cur.x-prev.x)
		var h1 := maxf(.0001,next.x-cur.x)
		var d0 := (_profile_axes(cur)-_profile_axes(prev))/h0
		var d1 := (_profile_axes(next)-_profile_axes(cur))/h1
		var slope := Vector3.ZERO
		for axis in 3:
			if i == 0:
				slope[axis] = d1[axis]
			elif i == PROFILE.size()-1:
				slope[axis] = d0[axis]
			elif d0[axis]*d1[axis] > 0.0:
				var w0 := 2*h1+h0
				var w1 := h1+2*h0
				slope[axis] = (w0+w1)/(w0/d0[axis]+w1/d1[axis])
		_profile_slopes.append(slope)


func _body(x: float, angle: float, lift := 0.0) -> Vector3:
	var k := 1
	while k < PROFILE.size() - 1 and PROFILE[k].x < x:
		k += 1
	var a: Vector4 = PROFILE[k - 1]
	var b: Vector4 = PROFILE[k]
	var h := b.x-a.x
	var t := clampf((x-a.x)/h,0.0,1.0)
	var t2 := t*t
	var t3 := t2*t
	var p := _profile_axes(a)*(2.0*t3-3.0*t2+1.0) + _profile_axes(b)*(-2.0*t3+3.0*t2)
	p += (_profile_slopes[k-1]*(t3-2.0*t2+t)+_profile_slopes[k]*(t3-t2))*h
	return Vector3(x,p.x+(p.y+lift)*cos(angle),(p.z+lift)*sin(angle))


func _tube(
	path: PackedVector3Array,
	start: float,
	end: float,
	ink: Variant,
	kind := PLATE,
	flex := 0.0,
	feel := 0.0,
	sides := 6,
	root_flex := 0.0
) -> void:
	var tangents := PackedVector3Array()
	var across := PackedVector3Array()
	var axis := Vector3.UP
	for k in path.size():
		var t := (path[mini(path.size() - 1, k + 1)] - path[maxi(0, k - 1)]).normalized()
		if absf(axis.dot(t)) > .999:
			axis = Vector3.FORWARD if absf(t.z) < .9 else Vector3.RIGHT
		axis = (axis - t * axis.dot(t)).normalized()
		across.append(axis)
		tangents.append(t)
	var steps := path.size() - 1
	var sample := func(u: float, v: float) -> Vector3:
		var k := roundi(u * steps)
		return path[k] + across[k].rotated(tangents[k], v * TAU) * lerpf(start, end, u)
	_surface(steps, sides, sample, ink, kind, flex, feel, root_flex)


func _bezier(points: Array, count := 24) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in count + 1:
		path.append(points[0].bezier_interpolate(points[1], points[2], points[3], float(i) / count))
	return path


func _eye(center: Vector3, radius: Vector3, ink: Color, style := PLATE) -> void:
	var sample := func(u: float, v: float):
		return (
			center
			+ radius * Vector3(cos(PI * u), sin(PI * u) * cos(v * TAU), sin(PI * u) * sin(v * TAU))
		)
	_surface(10, 16, sample, ink, style)


func _face(s: float) -> void:
	var mouth := PackedVector3Array()
	for k in 19:
		mouth.append(_body(-23.56 + k * .43, s * (1.88 - .21 * pow(k / 18., 3)), .064))
	_tube(mouth, .122, .075, DARK)
	for k in mouth.size():
		mouth[k].y -= .14
	_tube(mouth, .076, .025, IVORY, FILAMENT)
	var eye := _body(-17.96, s * 1.34, .065)
	_eye(eye, Vector3(.92, .64, .28), DARK)
	_eye(eye + Vector3(-.08, .04, .21 * s), Vector3(.62, .44, .16), GOLD)
	_eye(eye + Vector3(-.13, .04, .31 * s), Vector3(.44, .32, .14), IVORY, FILAMENT)
	_eye(eye + Vector3(-.19, .04, .44 * s), Vector3(.09, .24, .05), DARK)
	var brow := _bezier(
		[
			_body(-20.4, s * 1.34),
			_body(-18.5, s * .99, .58),
			_body(-14, s * 1.01, .72),
			Vector3(-10, 4.3, s * 3.7)
		]
	)
	_tube(brow, .33, .023, GOLD)
	for k in 4:
		var path := PackedVector3Array()
		for j in 12:
			var v := j / 11.
			path.append(_body(-15.9 + 1.13 * k + .72 * sin(v * PI), s * (1.29 + .81 * v), .08))
		_tube(path, .112, .056, IVORY if k == 0 else LUME, FILAMENT)
	var horn := _bezier(
		[
			_body(-16.4, .53 * s, -.2),
			Vector3(-14, 7.2, 3.5 * s),
			Vector3(-7.8, 6.1, 4.35 * s),
			Vector3(-4.1, 9.15, 4.7 * s)
		]
	)
	var gild := func(u: float, _v: float): return GOLD.lerp(IVORY, u * u)
	_tube(horn, .66, .018, gild, PLATE, 0, 0, 10)
	for branch in [5, 11, 16]:
		var a := horn[branch]
		_tube(
			_bezier(
				[
					a,
					a + Vector3(.12, 1, .2 * s),
					a + Vector3(.3, 1.7, .8 * s),
					a + Vector3(1.88, 2.8, .94 * s)
				],
				10
			),
			.36,
			.019,
			gild
		)
	for k in 3:
		var filament := _bezier(
			[
				_body(-21 + k * 1.9, s * (1.89 + k * .12)),
				Vector3(-24 + k * 2., -6, 7 * s),
				Vector3(-14, -8 + k, 6 * s),
				Vector3(-4 + k * 3, -9 + k * 1.7, 5 * s)
			]
		)
		_tube(filament, .164, .031, IVORY if k == 1 else LUME, FILAMENT, 0., 1. - k * .16)


func _sails(s: float) -> void:
	var fin := func(u: float, v: float) -> Vector3:
		var fan := sin(PI * u)
		var taper := 1. - pow(u, 2.26)
		var lead := -11.8 + 2.85 * u + 14.5 * u * u
		var rib := .29 * cos(v * 10 * PI) * fan
		return Vector3(
			lead + v * (14.1 + 1.44 * fan) * taper,
			-.04 + 1.1 * fan - .9 * u + rib - 2.7 * v * taper - .9 * u * u,
			s * (2.38 + 13.9 * u + (1.3 * cos(v * 10 * PI) - 2.1 * v) * u * taper)
		)
	var fluke := func(u: float, v: float):
		return Vector3(
			21.72 + 9.02 * u * u + v * 5.12 * (1. - u * u),
			-.23 + 2.85 * u * u + .6 * sin(PI * v) + 2.45 * s * u,
			s * (.02 + 9.42 * u + 1.4 * v * sin(PI * u))
		)
	var dye := func(u: float, v: float): return DARK.lerp(SEA, v).lerp(LUME, pow(u, 2.4))
	_surface(24, 32, fin, dye, FIN, 1.)
	_surface(18, 20, fluke, dye, FIN, .4)
	for k in 6:
		var rib := PackedVector3Array()
		var ray := PackedVector3Array()
		for j in 25:
			rib.append(fin.call(j / 24., k / 5.))
			ray.append(fluke.call(j / 24., k / 5.))
		_tube(rib, .24 if k == 0 else .11, .055, IVORY if k % 2 else GOLD, FILAMENT, 1.)
		_tube(ray, .16 if k == 0 else .072, .04, GOLD if k % 2 else LUME, FILAMENT, .4)
	for k in 3:
		var tip := 1. - k * .115
		var end: Vector3 = fluke.call(tip, .39)
		var streamer := _bezier(
			[
				end,
				end + Vector3(4, 1. - k * .25, s * 2),
				end + Vector3(8, -k, s * 3),
				end + Vector3(13 - k * 2, -k * 1.2, s * (3 - 2 * k))
			]
		)
		# Retain exactly the fluke's displacement where each streamer attaches.
		_tube(streamer, .139, .016, LUME if k != 1 else IVORY, FILAMENT, 0., .44, 6, .4 * tip)
	var keel := func(u: float, v: float):
		return Vector3(10 + 7 * u + 4 * v * (1 - u), -1.11 - 2.81 * u, s * (.5 + 4.8 * u))
	_surface(10, 8, keel, dye, FIN, .45)


func _ready() -> void:
	_prepare_profile()
	var shape := func(u: float, v: float): return _body(-23.6 + u * 50.6, v * TAU)
	var paint := func(_u: float, v: float):
		var angle := cos(v * TAU)
		return SEA.lerp(DARK, clampf(angle + .16, 0, 1)).lerp(
			Color(.61, .81, .88), clampf((-angle - .16) * 2.42, 0, 1)
		)
	_surface(98, 52, shape, paint, HIDE)
	for s in [-1., 1.]:
		_face(s)
		_sails(s)
		for j in 4:
			var path := PackedVector3Array()
			for k in 67:
				var x := -13. + k * .56
				var angle := .45 + .244 * j + .18 * sin(x * .32 + j * .62)
				path.append(_body(x, s * angle, .052))
			_tube(path, .092, .024, GOLD if j % 2 else SEA)
	for k in 14:
		var p := _body(-9.63 + 2.28 * k, 0., -.22)
		var h := (1. - k / 16.) * (4.73 if k == 0 else 3.2)
		var path := _bezier(
			[
				p,
				p + Vector3(.15, h * .51, 0),
				p + Vector3(.95, h * .86, 0),
				p + Vector3(2.26, h, .02)
			],
			8
		)
		var gild := func(u: float, _v: float): return DARK.lerp(IVORY, u * u)
		_tube(path, .11 + h * .17, .02, gild)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _joints
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_skin.shader = preload("res://native/leviathan_surface.gdshader")
	_verts.clear()
	_normals.clear()
	_uv.clear()
	_joints.clear()
	_colors.clear()
	_indices.clear()
	var beast := MeshInstance3D.new()
	beast.name = "Orra"
	beast.mesh = mesh
	beast.extra_cull_margin = 12.
	beast.material_override = _skin
	beast.scale = Vector3.ONE * .69
	beast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beast)
	_process(0.)


func _process(delta: float) -> void:
	_age += delta
	_skin.set_shader_parameter("age", _age)
	# Tangential entry, followed by broad turns around the clock district.
	var turn := maxf(0., _age - 12.)
	var phase := (_age * 1.18 + turn * 5.8 - 23.2 * (1. - exp(-turn * .25))) / 78.
	position = Vector3(
		-21. - 78. * sin(phase),
		40. + 1.35 * sin(_age * .53) + 16. * (1. - cos(phase)),
		-131. + 78. * cos(phase)
	)
	rotation = Vector3(.07 + .22 * sin(_age * .64), -phase, -.043 - .096 * cos(_age * .53))
