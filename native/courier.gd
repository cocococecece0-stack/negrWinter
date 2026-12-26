extends Node3D
## Articulated sun courier. All fittings on a moving part share one surface.
# Pigment alpha is a packed material ID, not transparency.
const INK = Color(.16,.226,.256,.04)
const LEATHER = Color(.25,.185,.134,.14)
const SILK = Color(.40,.155,.12,.04)
const BRASS = Color(.42,.38,.29,.42)
const GOLD = Color(.58,.53,.415,.42)
const STEEL = Color(.25,.285,.296,.42)
const ONYX = Color(.10,.135,.146,.31)
const LIGHT = Color(.37,.67,.60,.82)
const JADE = Color(.25,.39,.39,.14)
const VISOR = Color(.115,.19,.213,.61)
const HELMET = Color(.19,.245,.27,.26)
const SAIL = Color(.345,.40,.408,.04)
const STRAP = Color(.105,.121,.127,.14)
var skin := ShaderMaterial.new()
var batches := {}
var cache := {}
var rig := preload("res://native/courier_rig.gd").new()
var motion = preload("res://native/courier_motion.gd").new()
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


# Tailored loft, used for original helmet, pack, collar and boots.
# Rows describe y, width radius, depth radius and z offset.
func profile(n: Node3D, center: Vector3, rows: Array, col: Color, squareness := 1.0):
	var st: SurfaceTool = batches[n]
	var around := 32
	var prev: Array[Vector3] = []
	for j in rows.size():
		var row: Vector4 = rows[j]
		var points: Array[Vector3] = []
		for i in range(around+1):
			var a := TAU*float(i)/around
			var x := signf(sin(a))*pow(absf(sin(a)),squareness)
			var z := signf(cos(a))*pow(absf(cos(a)),squareness)
			points.append(center+Vector3(row.y*x,row.x,row.w+row.z*z))
		if j>0:
			for i in around:
				var u:=float(i)/around
				var du:=1./around
				var v:=float(j)/float(rows.size()-1)
				var dv:=1./float(rows.size()-1)
				var coords := [prev[i],prev[i+1],points[i+1],points[i]]
				var uv := [Vector2(u,v-dv),Vector2(u+du,v-dv),Vector2(u+du,v),Vector2(u,v)]
				for f in [0,2,1,0,3,2]:
					vertex(st,coords[f],uv[f],col)
		prev=points


func seam(n: Node3D, path: Array, radius: float, col: Color) -> void:
	for i in range(1,path.size()):
		rod(n,path[i-1],path[i],radius,col)


func face_shield(n: Node3D) -> void:
	var st: SurfaceTool = batches[n]
	var prev: Array[Vector3] = []
	for j in range(8):
		var v := float(j)/7.
		var row: Array[Vector3] = []
		for i in range(33):
			var u := float(i)/32.
			var a := (u-.5)*2.26
			var edge := absf(u-.5)*2.
			var width := lerpf(.128,.137,sin(PI*v))
			var depth := .132+.011*sin(PI*v)
			row.append(Vector3(sin(a)*width,.104+v*.094+.016*edge*edge,-depth*cos(a)-.022))
		if j:
			for i in 32:
				var pts := [prev[i],prev[i+1],row[i+1],row[i]]
				var u:=float(i)/32.
				for f in [0,1,2,0,2,3]:
					vertex(st,pts[f],Vector2(u+(1./32. if f in [1,2] else 0.),v-(1./7. if f in [0,1] else 0.)),VISOR)
		if j in [0,7]:
			seam(n,row,.007,STEEL)
		prev=row


# Tensioned technical fabric over a curved spar. The camera sees a
# continuous membrane, hem, and sewn ribs rather than metallic feathers.
func sail(n: Node3D,s: float, inner: bool):
	var st: SurfaceTool=batches[n]
	var points: Array = []
	var leading: Array[Vector3]=[]
	var trailing: Array[Vector3]=[]
	for j in 22:
		var u := float(j)/21.
		var lead := Vector3(s*u*(.57 if inner else 1.43),u*(.36 if inner else -.15),.026+.075*sin(u*PI))
		var length := (.64-.13*u) if inner else (.84*pow(1.-u,.72)+.018)
		var row: Array[Vector3]=[]
		for i in 11:
			var v := float(i)/10.
			row.append(lead+Vector3(s*v*(.11 if inner else .19)*sin(u*PI),-v*length,.085*sin(PI*v)*sin(PI*u)+.08*v))
		points.append(row)
		leading.append(row[0])
		trailing.append(row[10])
		if j:
			var before: Array=points[j-1]
			for i in 10:
				var cv: Color=STRAP if i==9 or j in [5,10,15,20] else SAIL
				var p: Array=[before[i],before[i+1],row[i+1],row[i]]
				for f in [0,1,2,0,2,3]:
					vertex(st,p[f],Vector2(u-(1./21. if f in [0,1] else 0.),(i+int(f in [1,2]))/10.),cv)
		if j in [0,5,10,15,21]:
			seam(n,row,.007,STEEL)
	seam(n,leading,.029 if inner else .019,STEEL)
	seam(n,trailing,.007,STRAP)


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
						Color(.45,.39,.31,.98)
						if j == 23 or (j == 21 and k % 2)
						else Color(.41,.16,.115,.98)
					)
					var uv := Vector2(
						(k + int(f == 1 or f == 2)) / 8., t - (1. / 26. if f < 2 else 0.)
					)
					vertex(st, pts[f], uv, col)
		prev = line


func _ready():
	sphere.height = 1.0
	sphere.radius = .5
	sphere.radial_segments = 28
	sphere.rings = 16
	hoop.outer_radius = .5
	hoop.inner_radius = .454
	hoop.rings = 32
	hoop.ring_segments = 6
	skin.shader = preload("res://native/courier_surface.gdshader")
	skin.set_shader_parameter("weave", load("res://assets/denim_fabric_diff_1k.jpg"))
	skin.set_shader_parameter("grain", load("res://assets/denim_fabric_nor_gl_1k.jpg"))
	skin.set_shader_parameter("alloy", load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	skin.set_shader_parameter("patina", load("res://assets/blue_metal_plate_rough_1k.jpg"))
	hips = joint(self, Vector3(0,.918,0))
	chest = joint(hips,Vector3(0,.08,0))
	head = joint(chest,Vector3(0,.51,0))
	# Human-scale neck and aeronautical helmet.
	profile(head,Vector3.ZERO,[Vector4(.018,.075,.080,0),Vector4(.048,.098,.100,.005),
		Vector4(.083,.119,.112,-.004),Vector4(.13,.127,.129,-.004),
		Vector4(.187,.131,.133,.002),Vector4(.23,.120,.122,.008),
		Vector4(.267,.094,.095,.008),Vector4(.288,.060,.062,.006),Vector4(.296,.003,.003,.006)],HELMET,.87)
	face_shield(head)
	profile(chest,Vector3.ZERO,[Vector4(.442,.155,.116,.004),Vector4(.472,.137,.115,.003),
		Vector4(.493,.105,.098,.0),Vector4(.508,.084,.084,0)],SILK,.71)
	for s in [-1,1]:
		seam(head,[Vector3(s*.132,.208,.001),Vector3(s*.114,.228,.06),Vector3(s*.082,.254,.082)],.005,ONYX)
		oval(head,Vector3(s*.127,.109,.012),Vector3(.028,.068,.086),ONYX)
		part(head,cube,Vector3(s*.132,.105,.022),Vector3(.013,.022,.041),STEEL)
	# Flight pack, harness webbing, removable power module, vents and stitching.
	profile(chest,Vector3(0,0,.181),[Vector4(.067,.075,.017,0),Vector4(.083,.143,.073,.005),
		Vector4(.112,.178,.117,.003),Vector4(.185,.185,.125,.009),Vector4(.36,.181,.118,.009),
		Vector4(.405,.16,.078,.002),Vector4(.426,.09,.025,-.003),Vector4(.429,.008,.008,0)],ONYX,.40)
	part(chest,cube,Vector3(0,.29,.30),Vector3(.105,.16,.025),STEEL)
	part(chest,cube,Vector3(0,.29,.317),Vector3(.088,.042,.012),VISOR)
	part(chest,cube,Vector3(0,.308,.326),Vector3(.051,.006,.003),LIGHT)
	for z in range(6):
		rod(chest,Vector3(-.061,.13+.012*z,.306),Vector3(.061,.13+.012*z,.306),.005,STRAP)
	for i in 2:
		var s:=float(2*i-1)
		seam(chest,[Vector3(s*.135,.43,.104),Vector3(s*.163,.465,-.006),
			Vector3(s*.155,.391,-.144),Vector3(s*.124,.28,-.17),Vector3(s*.111,.123,-.135),
			Vector3(s*.147,.085,.097)],.035,STRAP)
		part(chest,cube,Vector3(s*.137,.277,-.185),Vector3(.048,.041,.012),STEEL)
		part(chest,cube,Vector3(s*.178,.215,.274),Vector3(.046,.099,.025),BRASS)
		for j in 5:
			rod(chest,Vector3(s*.168,.23+j*.022,.294),Vector3(s*.21,.23+j*.022,.294),.004,STRAP)
		seam(chest,[Vector3(s*.166,.332,-.124),Vector3(s*.179,.263,-.128),Vector3(s*.159,.198,-.10)],.004,STEEL)
	# Narrow padded belt instead of oversized gold cuffs.
	profile(hips,Vector3.ZERO,[Vector4(.017,.206,.159,0),Vector4(.039,.211,.161,0),
		Vector4(.078,.199,.153,0),Vector4(.082,.194,.15,0)],STRAP,.68)
	part(hips,cube,Vector3(0,.052,-.163),Vector3(.086,.042,.018),STEEL)
	for s in [-1,1]:
		profile(hips,Vector3(s*.154,-.02,.069),[Vector4(-.135,.031,.027,0),Vector4(-.115,.072,.052,0),
			Vector4(-.024,.081,.053,0),Vector4(.013,.053,.038,0)],LEATHER,.50)
		rod(hips,Vector3(s*.092,-.018,.121),Vector3(s*.213,-.018,.121),.007,STRAP)
		var leg := joint(hips, Vector3(s*.112,0,0))
		var shin := joint(leg,Vector3(0,-.422,-.02))
		var foot := joint(shin,Vector3(0,-.388,.006))
		legs.append([leg,shin,foot])
		# Seat and trouser side seams; flatter articulated cloth knee pads.
		seam(leg,[Vector3(s*.104,-.03,.014),Vector3(s*.114,-.12,.011),
			Vector3(s*.099,-.229,-.005),Vector3(s*.087,-.33,-.012)],.004,STRAP)
		part(leg,cube,Vector3(s*.078,-.167,.045),Vector3(.081,.122,.087),INK,Vector3(.09,0,0))
		oval(shin,Vector3(0,-.026,-.076),Vector3(.133,.124,.061),ONYX)
		profile(shin,Vector3.ZERO,[Vector4(-.401,.073,.064,.005),Vector4(-.36,.075,.072,.007),
			Vector4(-.259,.076,.082,.003),Vector4(-.209,.073,.080,-.004),Vector4(-.199,.069,.078,-.004)],LEATHER,.78)
		profile(foot,Vector3.ZERO,[Vector4(-.100,.084,.149,-.059),Vector4(-.079,.088,.154,-.064),
			Vector4(-.047,.084,.149,-.061),Vector4(-.017,.081,.121,-.046),
			Vector4(.028,.069,.077,-.009),Vector4(.041,.053,.058,0)],LEATHER,.73)
		profile(foot,Vector3.ZERO,[Vector4(-.112,.085,.151,-.060),Vector4(-.094,.091,.154,-.062),
			Vector4(-.082,.087,.147,-.060)],STRAP,.66)
		for j in 5:
			rod(foot,Vector3(-.045,-.022+j*.006,-.112+j*.015),Vector3(.045,-.022+j*.006,-.112+j*.015),.006,STRAP)
			rod(foot,Vector3(-.076,-.105,-.18+j*.044),Vector3(-.056,-.105,-.18+j*.044),.008,ONYX)
		var arm := joint(chest,Vector3(.247*s,.374,0))
		var hand := joint(arm,Vector3(s*.035,-.292,.02))
		arms.append([arm,hand])
		# No helmet-sized pauldrons: a thin abrasion pad follows each deltoid.
		oval(arm,Vector3(s*.025,-.033,0),Vector3(.176,.139,.196),INK,s*.13)
		oval(arm,Vector3(s*.077,-.039,-.015),Vector3(.068,.105,.133),LEATHER,s*.12)
		seam(arm,[Vector3(s*.09,-.018,.016),Vector3(s*.094,-.096,.016),Vector3(s*.071,-.191,.01)],.004,STRAP)
		oval(hand,Vector3(0,-.094,-.034),Vector3(.126,.186,.104),INK)
		profile(hand,Vector3.ZERO,[Vector4(-.252,.058,.065,0),Vector4(-.205,.068,.071,0),
			Vector4(-.170,.064,.066,.0)],LEATHER,.75)
		oval(hand,Vector3(0,-.274,-.012),Vector3(.112,.126,.139),LEATHER)
		oval(hand,Vector3(-.047*s,-.271,-.060),Vector3(.045,.085,.056),LEATHER)
		for f in 4:
			oval(hand,Vector3(.005*s,-.327,.039-.029*f),Vector3(.074,.083,.035),LEATHER)
			rod(hand,Vector3(.037*s,-.303,.041-.029*f),Vector3(.037*s,-.324,.039-.029*f),.007,STRAP)
		if s>0:
			part(hand,cube,Vector3(.065*s,-.125,.027),Vector3(.027,.093,.058),ONYX)
			part(hand,cube,Vector3(.081*s,-.116,.027),Vector3(.005,.048,.039),VISOR)
			part(hand,cube,Vector3(.085*s,-.110,.027),Vector3(.003,.018,.025),LIGHT)
		var wing:=joint(chest,Vector3(s*.134,.301,.277))
		var tip:=joint(wing,Vector3(s*.542,.36,.022))
		frames.append(wing)
		tips.append(tip)
		oval(wing,Vector3.ZERO,Vector3(.135,.133,.079),STEEL)
		oval(tip,Vector3.ZERO,Vector3(.094,.095,.056),ONYX)
		sail(wing,float(s),true)
		sail(tip,float(s),false)
		if s>0:
			sash(chest,s,.68,.14)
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
	motion.bind(self)
	heading_prev = rotation.y
	animate(0., Vector3.ZERO, false, false, 0.)


func animate(dt: float, velocity: Vector3, flight: bool, web: bool, cast: float, grounded: bool = true, climbing: bool = false):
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
		frames[i].scale = Vector3.ONE * lerpf(.13,1.0,open)
		frames[i].visible=open>.032
		tips[i].rotation.z = s * lerpf(-1.38+sin(clock*2.0)*.025, -.13+sin(clock*2.55-.82)*.11,open)
	skin.set_shader_parameter("wind", clampf((speed+absf(velocity.y)*.55) * .054, 0., 1.))
	skin.set_shader_parameter("flare", power)
	motion.apply(dt,velocity,grounded,flight,web,climbing)
	rig.sync_pose()
