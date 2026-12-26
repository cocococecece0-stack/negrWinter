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

const SKIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float age;
varying float mode;
varying vec3 pigment;

void vertex() {
	float u=clamp((VERTEX.x+15.)/43.,0.,1.);
	float theta=age*1.32-u*6.25+3.75;
	float amp=.38+u*u*5.8;
	float trail=max(0.,VERTEX.x-26.);
	float dive=sin(theta)*amp+trail*.22*sin(theta-.094*trail);
	float slope=cos(theta)*amp*(-6.25/43.)+sin(theta)*11.6*u/43.;
	float flex=UV2.x;
	float flap=sin(age*1.33-.98*flex-.62)*.32*flex;
	float whisker=COLOR.a;
	float wave=sin(age*2.2-whisker*7.)*whisker;
	// Keep filaments and gold details visible at city scale.
	float dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	VERTEX+=NORMAL*smoothstep(26.,110.,dist)*.053*step(2.5,UV2.y)*(1.-.7*UV.x);
	VERTEX.y+=abs(VERTEX.z)*flap+wave*1.23+dive;
	VERTEX.z+=wave*sign(VERTEX.z)*.86+.75*u*sin(theta-.83);
	NORMAL.x-=slope*NORMAL.y;
	NORMAL.z-=flap*sign(VERTEX.z)*NORMAL.y;
	NORMAL=normalize(NORMAL);
	pigment=COLOR.rgb;
	mode=UV2.y;
}

void fragment() {
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	vec3 l=normalize(vec3(-.48,.78,.45));
	float facing=clamp(dot(n,VIEW),0.,1.);
	float rim=pow(1.-facing,2.25);
	float light=.42+.79*max(dot(l,n),0.);
	float gleam=pow(max(dot(n,normalize(l+VIEW)),0.),38.);
	float u=UV.x, w=UV.y;
	float pulse=.5+.5*cos(age*2.4-u*14.);
	vec3 opal=mix(vec3(.04,.78,.95),vec3(.49,.24,1.),.5+.5*cos(11.*facing-u*8.+w*7.));
	vec3 c=pigment*light+opal*rim*.74+vec3(gleam*.55);
	if(mode<.5){
		float flank=abs(w*2.-1.);
		float throat=1.-smoothstep(.29,.47,flank);
		float y=w*33.;
		float x=u*58.+.5*mod(floor(y),2.);
		float q=fract(y)-.5;
		float sc=fract(x+.82*q*q);
		float coverage=1.-smoothstep(.29,.85,fwidth(u)*58.);
		float ribs=.54+.46*abs(sin(w*84.+u*2.3));
		c*=mix(1.,.70+.35*sc+.24*smoothstep(.73,.93,sc),coverage);
		c=mix(c,c*ribs,throat*coverage);
		float line=flank-.454-.042*sin(11.*u);
		float seam=exp(-96.*abs(line));
		float spots=smoothstep(.56,.9,cos(117.*u))*exp(-2050.*pow(abs(line-.049),2.));
		c+=vec3(.19,1.3,1.42)*(seam+spots)*(.47+pulse)*smoothstep(.05,.23,u);
		c+=opal*.12*(1.-throat)*pulse;
	} else if(mode<1.5){
		float pleat=abs(sin(w*31.416+.8*sin(4.*u)));
		c*=.54+.42*pleat;
		c+=opal*(.32+.4*pulse)*pow(max(u,0.),1.45);
		c+=vec3(.24,.79,.91)*(.17+.46*pulse)*smoothstep(.91,.99,u);
	} else if(mode>2.5){
		c=pigment*(1.19+.62*pulse);
	} else {
		c+=pigment*.25;
	}
	// Keep the same pigment when the renderer uses a linear framebuffer.
	ALBEDO=OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
}
"""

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


func _body(x: float, angle: float, lift := 0.0) -> Vector3:
	var k := 1
	while k < PROFILE.size() - 1 and PROFILE[k].x < x:
		k += 1
	var a: Vector4 = PROFILE[k - 1]
	var b: Vector4 = PROFILE[k]
	var p := a.lerp(b, clampf((x - a.x) / (b.x - a.x), 0, 1))
	return Vector3(x, p.y + (p.z + lift) * cos(angle), (p.w + lift) * sin(angle))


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
	_skin.shader = Shader.new()
	_skin.shader.code = SKIN_SHADER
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
