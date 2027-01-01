extends RefCounted
## Quay furniture, tied arches and the public upper promenade.
const Kit = preload("res://native/xinhai_joinery.gd")

const INK := Color("173746")
const BRASS := Color("d9a056")
const TEA := Color("985434")
const JADE := Color("226562")
const RED := Color("ac3928")
const PEARL := Color("dfd8c1")
const LAMP := Color("ffbd78")
var bridges := {}
var deck: ArrayMesh
var bench: Mesh
var varnish: StandardMaterial3D

func _bridge(variant: int, roof, lock: bool) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .13
	preload("res://native/xinhai_craft.gd").waterfront(m)
	var paint: Color = Color("75523c") if lock else [Color("784638"),Color("3b6863"),INK][variant]
	for side in [-1.,1.]:
		var x: float = side*4.12
		preload("res://native/world/streets/river_craft.gd").dock(m,x,side)
		preload("res://native/world/streets/river_craft.gd").spandrel(m,x,side,lock or variant==1)
		# Short bronze returns tie each parapet to the quay across the
		# 120 x 200 mm offset. Stay on the outside of the clear span.
		for end: float in [-1.,1.]:
			var y := 1.067 if lock else .97
			var start := Vector3(3.88*side,y,9.98*end)
			preload("res://native/streetside/quay.gd").bridge(m,start,side)
			m.beam(start,Vector3(4.06*side,y,10.2*end),.125,.105,BRASS,Kit.METAL)
		for k in 16:
			var a := k*1.25-10.
			var b := a+1.25
			var root := Vector3(x,4.65*(1.-a*a*.01),a)
			var tip := Vector3(x,4.65*(1.-b*b*.01),b)
			m.beam(root,tip,.37,.41,paint,Kit.PAINT)
			# In the lock district use aged bronze and intermittent lanterns
			# rather than a continuous bright strip over the canal.
			if lock:
				m.strip(root+Vector3(.22*side,0,0),tip+Vector3(.22*side,0,0),.088,Vector3.RIGHT*side,BRASS.darkened(.27),Kit.METAL)
				if k in [4,8,12]: preload("res://native/xinhai_quay_ref.gd").lantern(m,root+Vector3(side*.23,-.69,0),k==8,.81)
			else:
				# Timber wraps on the market and pavilion spans, bronze in the port.
				var offset:=Vector3(.221*side,0,0)
				m.strip(root+offset,tip+offset,.139,Vector3.RIGHT*side,
					TEA if variant!=1 else BRASS.darkened(.21),Kit.ASH if variant!=1 else Kit.METAL)
				if k%4==2:
					var mid:=(root+tip)*.5+offset*1.06
					var dash:=(tip-root).normalized()*.126
					m.strip(mid-dash,mid+dash,.052,Vector3.RIGHT*side,LAMP,Kit.LIGHT)
			m.fine_detail = true
			# Flanged hangers follow the curve. Close bolts remain outside the walk.
			var plate := root+Vector3(side*.208,0,0)
			m.jamb(plate,Vector3(.073,.367,.31),paint.darkened(.16),Kit.METAL)
			for pin: float in [-1.,1.]:
				m.box(plate+Vector3(side*.051,.114*pin,.077*pin),Vector3(.042,.068,.061),BRASS,Kit.METAL)
			m.fine_detail = false
			if k<2 or k>14: continue
			var foot := Vector3(x,0,a)
			if variant==0 or k%2==0:
				m.beam(foot,root,.063,.074,BRASS)
			if variant==1:
				m.beam(foot,tip,.078,.095,PEARL)
			if variant==2 and k%3==1:
				roof._lantern(m,root-Vector3(0,1.56,0))
		m.fine_detail = true
		for span in 5:
			var start := Vector3(x+side*.234,.045,span*3.75-9.375)
			for k in 5:
				var t := k*.2
				var a := start+Vector3(0,-.25*sin(t*PI),3.75*t)
				var b := start+Vector3(0,-.25*sin((t+.2)*PI),3.75*(t+.2))
				m.beam(a,b,.034,.041,BRASS)
		m.fine_detail = false
		m.box(Vector3(x,-.21,0),Vector3(.53,.44,20.3),INK,Kit.METAL)
		for sign_x in [-1.,1.]:
			var toe := Vector3(x,-.53,sign_x*9.48)
			m.box(toe,Vector3(.99,1.48,1.42),PEARL)
			m.box(toe+Vector3.UP*.74,Vector3(1.1,.16,1.5),BRASS,Kit.METAL)
		# Recessed landing courses, fenders and skirting on the water side.
		for bank in [-1.,1.]:
			for k in 3:
				if lock:
					for j in 8:
						var p:=Vector3(14.*side+(j-3.5)*2.,-.67+.14*k,bank*(9.27+.23*k))
						m.box(p,Vector3(1.978,.16,.46),Color("8f8e83").lightened(.022*float((j+k)%4)),Kit.STONE)
				else: m.box(Vector3(14.*side,-.67+.14*k,bank*(9.27+.23*k)),Vector3(16.,.16,.46),PEARL)
			if lock: continue
			for j in 4:
				var at := Vector3((10.+j*11.)*side,0,bank*9.71)
				m.box(at+Vector3.UP*.42,Vector3(.4,1.98,.52),INK,Kit.METAL)
				m.box(at+Vector3.UP*1.54,Vector3(.48,.41,.52),LAMP,Kit.LIGHT)
				m.box(at+Vector3.UP*1.8,Vector3(.64,.12,.66),JADE,Kit.METAL)
				m.fine_detail = true
				for dx in [-.18,.18]:
					m.box(at+Vector3(dx,1.56,-.28*bank),Vector3(.047,.49,.04),BRASS,Kit.METAL)
				m.fine_detail = false
	return m.bake()

func _terrace(roof) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .079
	# Local +X is the climb. Absolute z=18..22, never over a walker at z=16.
	m.box(Vector3(0,3.35,0),Vector3(20,.32,4),JADE,Kit.PAINT)
	m.box(Vector3(0,3.52,0),Vector3(20,.045,4),TEA,Kit.ASH)
	for edge in [-1.,1.]:
		preload("res://native/world/streets/river_craft.gd").gallery(m,edge)
		for j in 5:
			var foot := Vector3(-9.6+j*4.8,-.09,edge*1.77)
			m.taper(foot,3.36,.195,.16,TEA if j%3 else Color("784337"),Kit.ASH,8)
			m.taper(foot,.43,.34,.23,PEARL,Kit.STONE,6)
			m.beam(foot+Vector3.UP*2.47,foot+Vector3(.84 if j<4 else -.84,3.4,0),.14,.16,BRASS)
		for y in [3.73,4.52]:
			m.box(Vector3(0,y,edge*1.92),Vector3(20,.095,.11),BRASS,Kit.METAL)
		for i in 21:
			m.box(Vector3(i-10,4,edge*1.92),Vector3(.071,1.,.095),RED,Kit.PAINT)
		m.beam(Vector3(-17.2,.92,edge*1.35),Vector3(-10,4.52,edge*1.35),.09,.095,BRASS)
		m.beam(Vector3(-17.2,-.2,edge*1.35),Vector3(-10,3.4,edge*1.35),.22,.27,JADE)
		for j in 6:
			m.box(Vector3(-17.16+j*1.4,.39+j*.7,edge*1.35),Vector3(.09,1.12,.09),RED,Kit.PAINT)
		for j in 3:
			var at := Vector3(3.6+j*2.8,3.54,edge*1.58)
			m.box(at+Vector3.UP*1.5,Vector3(.16,3.,.16),RED,Kit.PAINT)
			if j!=1: roof._lantern(m,at+Vector3(-.63,1.48,0))
	m.box(Vector3(10,4,0),Vector3(.12,1.,3.88),JADE,Kit.GLASS)
	for i in 20:
		var p := Vector3(-17.02+i*.36,i*.18,0)
		m.box(p,Vector3(.37,.18,2.7),PEARL)
		m.strip(p+Vector3(-.13,.097,-1.3),p+Vector3(-.13,.097,1.3),.046,Vector3.UP,BRASS)
	m.pose = Transform3D(Basis.from_scale(Vector3(.69,.79,.87)),Vector3(6.1,2.62,0))
	roof._roof(m)
	return m.bake()

func place(city, body, index: int):
	var style := posmod(index,3)
	var key := 3 if index==0 else style
	if not bridges.has(key): bridges[key] = _bridge(style,city.canal.roofs,index==0)
	if index==0:
		var lock = preload("res://native/xinhai_lock.gd")
		if not bridges.has("lock"): bridges["lock"] = lock.new().edgework()
		var edge := Kit.place(body,bridges["lock"],"LockIronwork",0.)
		# Keep the near index buffer of one bank independent of the other.
		for bank in [-1,1]:
			var rail := "bank"+str(bank)
			if not bridges.has(rail): bridges[rail] = lock.new().edgework(bank)
			Kit.place(edge,bridges[rail],"CastRail",0.)
		body.set_meta("bund",[edge])
		lock.plant(city,body)
	preload("res://native/xinhai_quay_ref.gd").boats(body,index)
	Kit.place(body,bridges[key],"TiedArch",182.)
	if not deck: deck = _terrace(city.canal.roofs)
	var bank := 1. if index%2==0 else -1.
	var origin := Vector3(-26,0,20*bank)
	Kit.place(body,deck,"TeaTerrace",129.).position = origin
	city._solid(body,origin+Vector3.UP*3.37,Vector3(20,.34,4))
	for edge in [-1.,1.]:
		city._solid(body,origin+Vector3(0,4,edge*1.92),Vector3(20,1.1,.12))
		city._solid(body,origin+Vector3(6.4,5,edge*1.58),Vector3(5.8,3.,.17))
		for j in 5:
			city._solid(body,origin+Vector3(-9.6+j*4.8,1.55,edge*1.77),Vector3(.39,3.4,.39))
	city._solid(body,origin+Vector3(10,4,0),Vector3(.12,1.,4))
	for side in [-1.,0.,1.]:
		var rise := .5 if side!=0 else -.135
		city._solid(body,origin+Vector3(-13.6,1.71+rise,side*1.35),Vector3(sqrt(64.8),1. if side else .24,.12 if side else 2.7))
		body.get_child(-1).rotation.z = atan(.5)
	_seating(city,body,origin)
	if absi(index)<=1: preload("res://native/streetside/quay.gd").terrace(body,origin,index)
	_lanterns(body)

func _seating(city, body, origin: Vector3):
	if not bench:
		var model = load("res://assets/scans/painted_wooden_bench.glb").instantiate()
		bench = model.find_children("*","MeshInstance3D",true,false)[0].mesh
		model.free()
		varnish = StandardMaterial3D.new()
		varnish.albedo_texture = load("res://assets/painted_wooden_bench_diff_1k.jpg")
		varnish.normal_enabled = true
		varnish.normal_texture = load("res://assets/painted_wooden_bench_nor_gl_1k.jpg")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bench
	mm.instance_count = 4
	for i in 4:
		var at := origin+Vector3(4.2+(i%2)*3.55,3.54 if i<2 else -.09,signf(origin.z)*1.1)
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,PI if origin.z>0 else 0.),at))
		city._solid(body,at+Vector3.UP*.41,Vector3(1.17,.82,.51))
	var seats := MultiMeshInstance3D.new()
	seats.name = "TeaBenches"
	seats.multimesh = mm
	seats.material_override = varnish
	seats.visibility_range_end = 41.
	seats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(seats)

# One batch per streamed quay. The four feet sit in the existing rails.
# The imported glass and the emissive lens keep their own surfaces.
var poles: MultiMesh
# Cache bounds at build time. A single row spans both banks and the
# empty space over the bridge. Never read a GPU instance back on a pan.
var lamp_bounds: Array[AABB] = []
var lens: StandardMaterial3D

func _lanterns(body: Node3D):
	if not poles:
		var lamp := preload("res://native/aurelia_fittings.gd").new()
		lamp._lamp()
		lens = lamp.bulb
		poles = MultiMesh.new()
		poles.transform_format = MultiMesh.TRANSFORM_3D
		poles.mesh = lamp.lamp_mesh
		poles.instance_count = 4
		var bounds := poles.mesh.get_aabb()
		var factor := 4.52/bounds.size.y
		for i in 4:
			var bank := 1. if i>=2 else -1.
			var basis := Basis(Vector3.UP,PI*.5*bank).scaled(Vector3.ONE*factor)
			var foot := Vector3(17. if i%2 else -17.,-.09,bank*10.2)
			var placement := Transform3D(basis,foot-Vector3.UP*bounds.position.y*factor)
			poles.set_instance_transform(i,placement)
			lamp_bounds.append((placement*bounds).grow(.12))
	var row := MultiMeshInstance3D.new()
	row.name = "LockLights"
	row.multimesh = poles
	row.visibility_range_end = 68.
	row.visibility_range_end_margin = 4.
	row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(row)
