extends RefCounted
## Canal gateway and ferry hall. The same indexed meshes serve both banks.
const Kit = preload("res://native/xinhai_joinery.gd")
const TILE = Color("204954")
const JADE = Color("327975")
const RED = Color("a93725")
const GOLD = Color("dfaa52")
const IVORY = Color("decda2")
const Quay = preload("res://native/xinhai_quay.gd")
const Marina = preload("res://native/xinhai_marina.gd")
var marina := Marina.new()
var quay := Quay.new()
var blocks := preload("res://native/xinhai_blocks.gd").new()
var stations := {}
var gates: ArrayMesh
var silhouette: ArrayMesh
var landing: ArrayMesh

func release():
	stations.clear()
	blocks.modules.clear()
	blocks.palette = null
	blocks.distance_mat.set_shader_parameter("rooms",null)
	quay = Quay.new()
	marina = Marina.new()
	gates = null
	silhouette = null
	landing = null

static func _point(x: float, pitch: float, side: float) -> Vector3:
	var lift := x*x*x*x*(.33+.65*pitch)
	return Vector3(x*(5.8+.89*pitch),5.12+lift+1.7*pow(1.-pitch,2.),pitch*side*2.68)

static func _roof(m: Kit):
	# Curved ceramic courses with exposed ridge tiles, rafter tails and a
	# second, outward facing fascia so the eaves read from below.
	for side in [-1.,1.]:
		for i in 16:
			var u := (i-8.)/8.
			var v := u+.125
			for k in 4:
				var low := k*.25
				var a := _point(u,low,side)
				var b := _point(u,low+.25,side)
				var c := _point(v,low+.25,side)
				var d := _point(v,low,side)
				if side>0: m.face(a,b,c,d,TILE,Kit.PAINT)
				else: m.face(d,c,b,a,TILE,Kit.PAINT)
				# Raised tile seams sit on the roof plane. The large outer
				# ridge is still a full beam when seen against the sky.
				m.fine_detail = true
				m.strip(a+Vector3.UP*.045,b+Vector3.UP*.045,.11,Vector3.UP,JADE,Kit.PAINT)
				m.fine_detail = false
				if i==15: m.beam(d,c,.12,.16,GOLD)
				if k==3:
					m.beam(b,c,.19,.23,JADE,Kit.PAINT)
					m.strip(b-Vector3.UP*.125,c-Vector3.UP*.125,.073,Vector3.BACK*side,GOLD)
				if k==0 and side>0: m.beam(a,d,.24,.24,GOLD)
			var lip := _point(u,1.,side)
			m.fine_detail = true
			m.beam(Vector3(u*5.2,4.82,0),lip-Vector3.UP*.2,.13,.14,RED,Kit.PAINT)
			m.fine_detail = false
		m.box(Vector3(0,4.82,side*1.35),Vector3(10.73,.28,.27),JADE,Kit.PAINT)
		m.box(Vector3(0,4.63,side*1.35),Vector3(10.68,.11,.3),GOLD,Kit.METAL)
	m.box(Vector3(0,4.99,0),Vector3(10.6,.18,3.94),TILE,Kit.PAINT)

static func _lantern(m: Kit, p: Vector3):
	m.taper(p,.16,.18,.37,RED,Kit.LIGHT)
	m.taper(p+Vector3.UP*.16,.64,.37,.37,Color("cf713b"),Kit.LIGHT)
	m.taper(p+Vector3.UP*.8,.16,.37,.18,RED,Kit.LIGHT)
	for y in [0.,.89]:
		m.taper(p+Vector3.UP*y,.09,.23,.23,GOLD,Kit.METAL)
	m.taper(p-Vector3.UP*.33,.33,.08,.03,GOLD,Kit.PAINT)
	m.taper(p+Vector3.UP*.94,.51,.023,.023,RED,Kit.METAL)

func span(body: Node3D):
	if not gates:
		var m := Kit.new()
		m.lod_error = .12
		var shadow := Kit.new()
		for bank in [-1.,1.]:
			m.pose = Transform3D(Basis.IDENTITY,Vector3(0,0,bank*18.))
			shadow.pose = m.pose
			_roof(m)
			shadow.box(Vector3(0,4.99,0),Vector3(10.6,.18,3.94),TILE)
			for side in [-1.,1.]:
				var p := Vector3(side*4.,0.,0.)
				shadow.box(p+Vector3.UP*2.4,Vector3(.73,4.8,.73),RED)
				for i in 6:
					var a: float = (i-3.)*side/3.
					var b: float = (i-2.)*side/3.
					shadow.face(_point(a,0.,side),_point(a,1.,side),_point(b,1.,side),_point(b,0.,side),TILE,Kit.PAINT)
				m.taper(p,.54,.55,.41,IVORY)
				var timber:=Color("735039") if bank<0. else Color("824638")
				m.taper(p+Vector3.UP*.54,4.06,.41,.39,timber,Kit.ASH)
				m.taper(p+Vector3.UP*.62,.21,.423,.417,TILE,Kit.METAL)
				for j in 2:
					var foot:=p+Vector3(0,3.21+j*.42,.18*bank)
					m.beam(foot,foot+Vector3(-side*(.96+.47*j),.82,0),.144,.19,timber,Kit.ASH)
				m.fine_detail = true
				for y in [.54,3.66,4.36]:
					m.taper(p+Vector3.UP*y,.12,.45,.45,GOLD,Kit.METAL)
				for tier in 3:
					var length := 1.24+.73*tier
					m.box(p+Vector3.UP*(3.93+.29*tier),Vector3(length,.23,.78),JADE if tier==1 else RED,Kit.PAINT)
					m.box(p+Vector3.UP*(4.06+.29*tier),Vector3(.67,.18,length),GOLD,Kit.METAL)
				m.fine_detail = false
				_lantern(m,Vector3(2.52*side,3.25,-1.38*bank))
				m.beam(p+Vector3.UP*3.12,Vector3(2.34*side,4.73,0),.19,.22,RED)
			m.fine_detail = true
			for j in 9:
				m.box(Vector3((j-4)*.48,4.22,0),Vector3(.34,.34,.17),GOLD,Kit.METAL,Basis(Vector3.BACK,PI*.25))
			# Gold sunrise over two waves, facing the crossing on either bank.
			m.pose = Transform3D(Basis(Vector3.UP,PI if bank>0. else 0.),Vector3(0.,4.22,17.83*bank))
			m.box(Vector3.ZERO,Vector3(1.69,.82,.125),GOLD,Kit.METAL)
			m.box(Vector3(0,0,.083),Vector3(1.58,.71,.082),TILE,Kit.PAINT)
			m.box(Vector3(0,.11,.139),Vector3(.22,.22,.025),GOLD,Kit.LIGHT,Basis(Vector3.BACK,PI*.25))
			for j in 2:
				for i in 6:
					var a := Vector3((i-3)*.22,-.21+.115*j,.144)
					m.strip(a+Vector3.UP*(.077*(i%2)),a+Vector3(.22,.077*(1-i%2),0),.046,Vector3.BACK,GOLD,Kit.METAL)
			m.fine_detail = false
		m.pose = Transform3D.IDENTITY
		m.fine_detail = true
		for side in [-1.,1.]:
			for bank in [-1.,1.]:
				_bamboo(m,Vector3(side*5.52,-.1,bank*10.16),side*bank)
				# Waterline cap and mooring posts stop short of the ferry.
				m.box(Vector3(side*27.,-.26,bank*9.9),Vector3(46.,.22,.37),TILE)
				for x in [7.,16.,34.,43.]:
					var foot := Vector3(side*x,-.84,bank*9.79)
					m.taper(foot,1.04,.28,.25,RED,Kit.PAINT,6)
					m.taper(foot+Vector3.UP*.98,.18,.31,.26,GOLD,Kit.METAL,6)
					m.taper(foot+Vector3.UP*1.16,.07,.26,.002,GOLD,Kit.METAL,6)
			for i in 11:
				var post := Vector3(side*3.88,.96,i*2.-10.)
				m.taper(post,.26,.19,.07,IVORY)
				if i==10: continue
				for sign_x in [-1.,1.]:
					m.beam(post+Vector3(0,-.49,1.+sign_x*.8),post+Vector3(0,-.09,1.),.084,.084,RED)
					m.beam(post+Vector3(0,-.49,1.+sign_x*.8),post+Vector3(0,-.83,1.),.084,.084,RED)
		gates = m.bake()
		silhouette = shadow.bake(true)
	Kit.place(body,gates,"MoonGates",204.,silhouette)

static func _bamboo(m: Kit, p: Vector3, lean: float):
	# Pots straddle the existing shore rail, outside the walk and ferry stops.
	m.taper(p,.78,.46,.62,TILE,Kit.PAINT)
	m.taper(p+Vector3.UP*.76,.09,.65,.65,GOLD,Kit.METAL)
	m.box(p+Vector3.UP*.8,Vector3(.85,.08,.85),Color("2e3728"))
	for j in 5:
		var root := p+Vector3((j-2)*.13,.82,.15*cos(j*2.))
		var tip := root+Vector3((j-2)*.34*lean,1.82+posmod(j*13,7)*.32,.17*sin(j*4.))
		m.beam(root,tip,.053,.05,Color("708042"),Kit.PAINT)
		for k in 9:
			var leaf := root.lerp(tip,.4+k*.071)
			var end := leaf+Vector3((.35+.32*sin(k*1.37))*(-1. if k%2 else 1.),.38*cos(k*1.4),.25*sin(j+k))
			var width := Vector3.UP*(.055+.023*(k%3))
			var mid := leaf.lerp(end,.43)+Vector3.UP*.12
			var green := Color("6a9141") if (k+j)%3 else Color("306442")
			m.face(leaf,mid-width,end,mid+width,green,Kit.PAINT)
			m.face(leaf,mid+width,end,mid-width,green,Kit.PAINT)

func _screen_frame(carved: bool) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .085
	for side in [-1.,1.]:
		for j in 5:
			var x: float = side*(3.3+j*2.)
			if carved:
				for y in [.51,3.77]:
					m.box(Vector3(x,y,.042),Vector3(1.95,.57 if y<1. else .38,.21),RED,Kit.ASH)
				for y in [.82,3.58]:
					m.box(Vector3(x,y,.124),Vector3(1.96,.105,.25),GOLD,Kit.METAL)
				continue
			m.box(Vector3(x,2.26,0),Vector3(1.7,2.69,.21),TILE,Kit.GLASS)
			for k in 4:
				m.box(Vector3(x+(k-1.5)*.39,2.26,.143),Vector3(.055,2.66,.065),GOLD,Kit.METAL)
			for y in [1.34,2.78,3.26]:
				m.box(Vector3(x,y,.144),Vector3(1.77,.06,.09),GOLD,Kit.METAL)
		for x in [3.3,9.3]:
			_lantern(m,Vector3(x*side,2.76,.89))
	for i in 23:
		m.box(Vector3(i*1.1-12.1,4.12,.62),Vector3(.15,.19,1.51),RED,Kit.PAINT)
	m.box(Vector3(0,4.24,.63),Vector3(26.,.16,1.63),JADE,Kit.INLAY)
	m.box(Vector3(0,4.14,1.42),Vector3(26.,.095,.08),GOLD,Kit.METAL)
	return m.bake()

func hall(parent: Node3D, bank: float):
	if not landing: landing = _screen_frame(false)
	var node := Kit.place(parent,landing,"FerryScreens",98.)
	node.position.z = 24.76*bank
	node.rotation.y = PI if bank>0 else 0.
	if parent.index==1:
		# Keep the old screen as a far proxy. Godot selects the near
		# children together, with one switch distance for the entire front.
		node.visibility_range_begin = 44.
		node.visibility_range_begin_margin = 2.
		var close := Kit.place(node,_screen_frame(true),"CarvedFrame",0.)
		close.visibility_parent = NodePath("..")
		preload("res://native/xinhai_lantern_hall.gd").front(node)
