extends Node3D
## Articulated sun courier. All fittings on a moving part share one surface.
const INK = Color(0.085, 0.13, 0.185, 0.04)
const LEATHER = Color(0.21, 0.124, 0.105, 0.04)
const SILK = Color(0.39, 0.004, 0.022, 0.04)
const BRASS = Color(0.95, 0.61, 0.23, 0.42)
const GOLD = Color(1.0, 0.81, 0.45, 0.42)
const STEEL = Color(0.17, 0.24, 0.34, 0.42)
const ONYX = Color(0.069, 0.092, 0.14, 0.42)
const LIGHT = Color(0.11, 0.96, 1.0, 0.82)
const JADE = Color(0.098, 0.4, 0.45, 0.42)
var skin := ShaderMaterial.new()
var batches := {}
var cache := {}
var rig := preload("res://native/courier_rig.gd").new()
var running_phase := 0.0
var bank := 0.0
var heading_prev := 0.0
var previous_vertical := 0.0
var land_pulse := 0.0
var legs := []
var arms := []
var tips := []
var frames := []
var chest: Node3D
var head: Node3D
var hips: Node3D
var clock := 0.0
var gait := 0.0
var run := 0.0
var open := 0.0
var hook := 0.0
var power := 0.0
var sphere := SphereMesh.new()
var cube := BoxMesh.new()
var hoop := TorusMesh.new()


func joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	batches[n] = st
	return n


func vertex(st: SurfaceTool, p: Vector3, uv: Vector2, col: Color):
	st.set_color(col)
	st.set_uv(uv)
	st.add_vertex(p)


func part(
	n: Node3D, shape: PrimitiveMesh, p: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO
):
	var basis_local := Basis.from_euler(rot).scaled_local(size)
	var st: SurfaceTool = batches[n]
	if not cache.has(shape):
		cache[shape] = shape.get_mesh_arrays()
	var a: Array = cache[shape]
	for idx in a[Mesh.ARRAY_INDEX]:
		vertex(st, p + basis_local * a[Mesh.ARRAY_VERTEX][idx], a[Mesh.ARRAY_TEX_UV][idx], col)


func oval(n: Node3D, p: Vector3, size: Vector3, col: Color, z := 0.0):
	part(n, sphere, p, size, col, Vector3(0, 0, z))


func rod(n: Node3D, p: Vector3, q: Vector3, r: float, col: Color):
	var rot := Quaternion(Vector3.UP, (p - q).normalized()).get_euler()
	part(n, cube, (p + q) * 0.5, Vector3(r, p.distance_to(q), r), col, rot)


# Each vane has a folded spine and two softly curved edges.
func vane(n: Node3D, p: Vector3, q: Vector3, width: float, col: Color, accent: Color):
	var side: Vector3 = (q - p).cross(Vector3.BACK).normalized() * width
	var prev: Array = []
	var st: SurfaceTool = batches[n]
	for j in 11:
		var t := j * 0.1
		var w := pow(maxf(sin(t * PI), 0.002), 0.66) * (1.3 - t * .56)
		var pt := p.lerp(q, t) + side * sin(t * PI) * 0.43
		var row := [pt - side * w, pt + Vector3(0, 0, w * width * .57), pt + side * w]
		if j:
			for k in 2:
				var points := [prev[k], prev[k + 1], row[k + 1], row[k]]
				for f in [0, 1, 2, 0, 2, 3]:
					var tint: Color = accent if j == 9 else col
					var uv := Vector2(float(int(f == 1 or f == 2)), t - (.1 if f < 2 else 0.0))
					vertex(st, points[f], uv, tint)
			rod(n, prev[1], row[1], width * .09, accent if j < 6 else BRASS)
		prev = row


func sash(n: Node3D, s: int, length: float, width: float):
	var prev: Array = []
	var st: SurfaceTool = batches[n]
	for j in 27:
		var t := float(j) / 26.0
		var line: Array = []
		for k in 9:
			var u := float(k) / 8.0
			var a := t * (1.0 - pow(t, 5.0) * (.025 * sin(k * 25.6) + .1 * u + .06 * cos(k * 3.1)))
			var x := (
				-.116
				- .32 * sin(a * 1.74)
				- a * .15
				+ s * (.067 + a * .092)
				+ (u - .5) * width * .81
			)
			line.append(
				Vector3(x, .489 - length * a, .123 + a * .531 + .019 * sin(u * 11. + a * 12.))
			)
		if j:
			for k in 8:
				var pts := [prev[k], prev[k + 1], line[k + 1], line[k]]
				for f in [0, 1, 2, 0, 2, 3]:
					var col := (
						Color(1, .54, .23, .98)
						if j == 23 or (j == 21 and k % 2)
						else Color(.43, .004, .015, .98)
					)
					var uv := Vector2(
						(k + int(f == 1 or f == 2)) / 8., t - (1. / 26. if f < 2 else 0.)
					)
					vertex(st, pts[f], uv, col)
		prev = line


func _ready():
	sphere.height = 1.0
	sphere.radius = .5
	sphere.radial_segments = 16
	sphere.rings = 9
	hoop.outer_radius = .5
	hoop.inner_radius = .454
	hoop.rings = 32
	hoop.ring_segments = 6
	skin.shader = preload("res://native/courier_surface.gdshader")
	skin.set_shader_parameter("weave", load("res://assets/denim_fabric_diff_1k.jpg"))
	skin.set_shader_parameter("grain", load("res://assets/denim_fabric_nor_gl_1k.jpg"))
	skin.set_shader_parameter("alloy", load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	skin.set_shader_parameter("patina", load("res://assets/blue_metal_plate_rough_1k.jpg"))
	hips = joint(self, Vector3(0, .918, 0))
	chest = joint(hips, Vector3(0, .08, 0))
	head = joint(chest, Vector3(0, .51, 0))
	oval(head, Vector3(0, .16, .015), Vector3(.342, .397, .368), INK)
	oval(head, Vector3(0, .127, -.092), Vector3(.292, .29, .205), ONYX)
	oval(head, Vector3(0, .151, -.18), Vector3(.252, .064, .041), BRASS)
	oval(head, Vector3(0, .152, -.19), Vector3(.244, .038, .048), LIGHT)
	oval(chest, Vector3(0, .31, 0), Vector3(.53, .369, .376), ONYX)
	for i in 4:
		var y := .105 + i * .034
		oval(
			chest,
			Vector3(0, y, -.057),
			Vector3(.41 + i * .009, .079, .236),
			STEEL if i % 2 else ONYX
		)
		oval(chest, Vector3(0, y - .009, -.058), Vector3(.41 + i * .009, .072, .236), BRASS)
	for i in 3:
		oval(
			hips,
			Vector3(0, .041 + i * .037, 0),
			Vector3(.437, .095, .357),
			LEATHER if i != 1 else BRASS
		)
		oval(
			chest,
			Vector3(0, .47 + i * .035, 0),
			Vector3(.49 - i * .043, .134, .425 - i * .04),
			SILK,
			.05 + i * .1
		)
	# Concentric astrolabe at the wing hinge
	for i in 3:
		part(
			chest,
			hoop,
			Vector3(0, .31, .198),
			Vector3.ONE * (.291 - i * .07),
			[BRASS, LIGHT, GOLD][i],
			Vector3(PI / 2, 0, 0)
		)
	oval(chest, Vector3(0, .31, .208), Vector3(.076, .114, .048), LIGHT)
	for s in [-1, 1]:
		# Inlaid lines on the curved hood and prayer mask
		for j in 10:
			var u := float(j) * .1
			var a := PI * (u - .5) * .85
			var b := PI * (u - .4) * .85
			rod(
				head,
				Vector3(s * .086 * cos(a), .16 + .18 * sin(a), .015 + .157 * cos(a)),
				Vector3(s * .086 * cos(b), .16 + .18 * sin(b), .015 + .157 * cos(b)),
				.009,
				BRASS
			)
		rod(head, Vector3(s * .102, .151, -.199), Vector3(0, .241, -.183), .012, BRASS)
		rod(head, Vector3(s * .102, .122, -.196), Vector3(0, .045, -.191), .012, BRASS)
		for j in 3:
			rod(
				head,
				Vector3(s * (.025 + j * .022), .119, -.203),
				Vector3(s * (.016 + j * .014), .063 + j * .011, -.198),
				.011,
				STEEL
			)
		for j in 3:
			rod(
				chest,
				Vector3(s * .218, .33 + j * .025, -.112),
				Vector3(0, .211 + j * .03, -.196),
				.012,
				BRASS if j == 0 else STEEL
			)
		rod(chest, Vector3(0, .218, -.201), Vector3(.101 * s, .31, -.191), .013, GOLD)
		rod(chest, Vector3(.101 * s, .31, -.191), Vector3(0, .388, -.193), .013, GOLD)
		oval(chest, Vector3(0, .309, -.193), Vector3(.054, .085, .042), LIGHT)
		part(
			hips,
			cube,
			Vector3(.181 * s, .033, -.084),
			Vector3(.102, .146, .105),
			LEATHER,
			Vector3(0, -s * .54, 0)
		)
		part(
			hips,
			cube,
			Vector3(.196 * s, .044, -.114),
			Vector3(.087, .064, .055),
			BRASS,
			Vector3(0, -s * .54, 0)
		)
		rod(head, Vector3(s * .109, .22, .159), Vector3(0, .341, .103), .011, BRASS)
		rod(chest, Vector3(s * .18, .109, .113), Vector3(0, .285, .18), .032, GOLD)
		oval(head, Vector3(s * .155, .14, -.025), Vector3(.046, .116, .119), BRASS)
		oval(head, Vector3(s * .171, .14, -.025), Vector3(.025, .081, .079), LIGHT)
		vane(head, Vector3(s * .15, .142, .016), Vector3(s * .223, .365, .101), .029, BRASS, GOLD)
		var leg := joint(hips, Vector3(s * .112, 0, 0))
		var shin := joint(leg, Vector3(0, -.422, -.02))
		var foot := joint(shin, Vector3(0, -.388, .006))
		legs.append([leg, shin, foot])
		oval(leg, Vector3(0, -.259, 0), Vector3(.215, .071, .241), LEATHER)
		oval(leg, Vector3(0, -.31, 0), Vector3(.198, .02, .221), BRASS)
		oval(leg, Vector3(s * .082, -.164, .0), Vector3(.063, .249, .177), STEEL)
		for j in 3:
			rod(
				leg,
				Vector3(s * .108, -.122 - .038 * j, -.04),
				Vector3(s * .1, -.155 - .038 * j, .065),
				.011,
				BRASS
			)
			rod(
				shin,
				Vector3(s * .055, -.089 - .053 * j, .083),
				Vector3(-s * .047, -.178 - .053 * j, .084),
				.012,
				LEATHER
			)
		oval(shin, Vector3(0, -.195, .008), Vector3(.178, .514, .189), LEATHER)
		oval(shin, Vector3(0, -.139, 0), Vector3(.193, .362, .21), STEEL)
		oval(shin, Vector3(0, -.067, 0), Vector3(.199, .046, .219), BRASS)
		oval(shin, Vector3(0, -.023, -.09), Vector3(.142, .176, .103), ONYX)
		oval(foot, Vector3(0, -.015, -.054), Vector3(.187, .177, .331), ONYX)
		oval(foot, Vector3(0, -.068, -.064), Vector3(.185, .076, .343), LEATHER)
		rod(foot, Vector3(.061, -.042, .075), Vector3(-.061, -.042, .075), .023, BRASS)
		rod(shin, Vector3(.064, -.31, .073), Vector3(-.064, -.31, .073), .027, STEEL)
		oval(shin, Vector3(0, -.359, -.03), Vector3(.167, .031, .174), BRASS)
		var arm := joint(chest, Vector3(.259 * s, .376, 0))
		var hand := joint(arm, Vector3(s * .035, -.292, .02))
		arms.append([arm, hand])
		for i in 3:
			var size := Vector3(.219 - i * .012, .162, .283 - i * .02)
			oval(arm, Vector3(s * .029, -.003 - i * .055, 0), size, BRASS, s * .22)
			oval(
				arm, Vector3(s * .029, .012 - i * .055, 0), size, STEEL if i == 0 else ONYX, s * .22
			)
		oval(hand, Vector3(0, -.118, 0), Vector3(.142, .336, .156), STEEL)
		oval(hand, Vector3(0, -.282, -.01), Vector3(.113, .131, .139), ONYX)
		oval(hand, Vector3(-.04 * s, -.28, -.065), Vector3(.048, .093, .06), LEATHER)
		for f in 4:
			oval(hand, Vector3(.01 * s, -.334, .039 - .033 * f), Vector3(.083, .093, .04), LEATHER)
			oval(hand, Vector3(.04 * s, -.31, .039 - .033 * f), Vector3(.036, .039, .032), BRASS)
		for i in 3:
			oval(
				hand,
				Vector3(0, -.135 - i * .039, 0),
				Vector3(.145 - i * .009, .037, .16 - i * .009),
				LIGHT if i == 1 else BRASS
			)
		var wing := joint(chest, Vector3(s * .138, .333, .139))
		var tip := joint(wing, Vector3(s * .542, .392, 0))
		frames.append(wing)
		tips.append(tip)
		rod(wing, Vector3.ZERO, tip.position, .063, BRASS)
		rod(wing, Vector3(0, 0, .031), tip.position + Vector3(0, 0, .031), .026, LIGHT)
		oval(tip, Vector3.ZERO, Vector3(.165, .165, .14), BRASS)
		oval(tip, Vector3(0, 0, .051), Vector3(.119, .119, .067), LIGHT)
		for j in 10:
			var u := j / 9.
			vane(
				wing,
				Vector3(s * u * .51, u * .37, .01),
				Vector3(s * (.15 + u * .95), -.69 + u * .38, .07),
				.082,
				ONYX,
				JADE
			)
		for j in 13:
			var u := j / 12.
			var end := Vector3(s * (1.57 - u * .96), .18 - u * 1.13 + .16 * u * u, .14)
			vane(
				tip,
				Vector3(s * (1. - u) * .48, -u * .13, .0),
				end,
				.113,
				STEEL if j % 2 else ONYX,
				LIGHT if j % 3 == 0 else GOLD
			)
		for j in 12:
			var u := j / 11.
			vane(
				tip,
				Vector3(0, -.012, .07),
				Vector3(s * (1.06 - u * .76), .132 - .71 * u, .19),
				.089,
				JADE if j % 2 else STEEL,
				BRASS
			)
		for j in 7:
			var u := j / 6.
			vane(
				wing,
				Vector3(s * u * .487, u * .38, .06),
				Vector3(s * (.183 + u * .73), -.22 + u * .454, .204),
				.083,
				STEEL,
				GOLD
			)
		sash(chest, s, .962 if s > 0 else 1.066, .203 if s > 0 else .105)
	for n in batches:
		var st: SurfaceTool = batches[n]
		st.generate_normals()
		st.generate_tangents()
		st.index()
		var inst := MeshInstance3D.new()
		inst.mesh = st.commit()
		inst.material_override = skin
		n.add_child(inst)
	batches.clear()
	cache.clear()
	add_child(rig)
	rig.build(self,skin)
	heading_prev = rotation.y
	animate(0., Vector3.ZERO, false, false, 0.)


func animate(dt: float, velocity: Vector3, flight: bool, web: bool, cast: float):
	if not is_instance_valid(hips):
		return
	clock += dt
	var speed := Vector2(velocity.x, velocity.z).length()
	var ease := 1.0 - exp(-10.5 * dt)
	var moving_air := flight or web
	run = lerpf(run, 0.0 if moving_air else clampf(speed / 4.8, 0.0, 1.0), ease)
	open = lerpf(open, float(flight), 1.0 - exp(-(6.4 if flight else 8.0) * dt))
	hook = lerpf(hook, float(web), ease)
	power = maxf(cast, power - dt * 2.8)
	var turn := angle_difference(heading_prev, rotation.y) / maxf(dt, 0.0001)
	heading_prev = rotation.y
	bank = lerpf(bank, clampf(turn * .17, -.48, .48) * maxf(open,hook*.65), 1.0-exp(-5.2*dt))
	if not moving_air and velocity.y > -0.6 and previous_vertical < -5.0:
		land_pulse = minf(1.0,-previous_vertical/17.0)
	previous_vertical = velocity.y
	land_pulse *= exp(-9.0*dt)
	# Phase follows distance in walk and eases into a faster, longer running stride.
	running_phase = lerpf(running_phase, smoothstep(4.2, 9.5, speed), ease)
	gait = fmod(gait + dt * lerpf(2.15, 1.12, running_phase) * clampf(speed, 0.0, 12.0), TAU)
	hips.position = Vector3(
		sin(gait) * .019 * run, .918 + sin(clock*2.2)*.006 + run*(.038*abs(sin(gait))-.026) - .062*land_pulse,
		0.0)
	hips.rotation = Vector3(-.91*open - .12*run + .20*hook - .13*land_pulse, .105*sin(gait)*run, -bank)
	chest.rotation = Vector3(.075*land_pulse, -.24*sin(gait)*run, .04*cos(gait)*run)
	head.rotation = Vector3(.63*open + .06*hook, .05*sin(clock*.9) + .12*sin(gait)*run, bank*.34)
	var flap := sin(clock * 2.55)
	var pitch_load := clampf(-velocity.y * .009, -.19, .23)
	for i in 2:
		var s := float(2*i - 1)
		var phase := gait + (PI if i == 0 else 0.0)
		var stride := sin(phase)*run
		var lift := maxf(0.0,cos(phase))*run
		var thigh := .62*stride + .235*lift*running_phase + .23*hook + .17*open*s + .33*land_pulse
		var knee := -.065 - lift*(.53+.46*running_phase) - .53*open - .65*hook - .74*land_pulse
		legs[i][0].rotation = Vector3(thigh, 0.0, -s*(.022+.095*open))
		legs[i][1].rotation.x = knee
		# Heel/toe roll and stance compensation. The falling knee no longer
		# forces the entire boot to point down on the planted half-cycle.
		legs[i][2].rotation.x = -(thigh+knee)*lerpf(.82,.42,lift) + .17*stride - .27*open
		arms[i][0].rotation = Vector3(-.62*stride - .105 - .72*open + power*1.3 + hook*i*2.58,
			-.13*s*open, s*(.105+1.04*open+.12*absf(bank)))
		arms[i][1].rotation.x = .32 + run*(.30+.28*running_phase) - .20*open
		frames[i].rotation = Vector3(pitch_load*open, -s*lerpf(.55,.14+flap*.08,open),
			s*lerpf(-.27,.12+flap*.14,open)+bank*.32*open)
		frames[i].scale = Vector3.ONE * lerpf(.44,1.0,open)
		tips[i].rotation.z = s * lerpf(-1.38+sin(clock*2.0)*.025, -.13+sin(clock*2.55-.82)*.11,open)
	skin.set_shader_parameter("wind", clampf((speed+absf(velocity.y)*.55) * .054, 0., 1.))
	skin.set_shader_parameter("flare", power)
	rig.sync_pose()
