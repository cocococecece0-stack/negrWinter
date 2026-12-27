extends RefCounted
## Canal gateway and ferry hall. The same indexed meshes serve both banks.
const Kit = preload("res://native/architecture_mesh.gd")
const TILE = Color("204954")
const JADE = Color("327975")
const RED = Color("a93725")
const GOLD = Color("dfaa52")
const IVORY = Color("decda2")
var gates: ArrayMesh
var silhouette: ArrayMesh
var landing: ArrayMesh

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
				m.beam(a,b,.085,.12,JADE,Kit.PAINT)
				if i==15: m.beam(d,c,.12,.16,GOLD)
				if k==3:
					m.beam(b,c,.19,.23,JADE,Kit.PAINT)
					m.beam(b-Vector3.UP*.14,c-Vector3.UP*.14,.066,.12,GOLD)
				if k==0 and side>0: m.beam(a,d,.24,.24,GOLD)
			var lip := _point(u,1.,side)
			m.beam(Vector3(u*5.2,4.82,0),lip-Vector3.UP*.2,.13,.14,RED,Kit.PAINT)
		m.box(Vector3(0,4.82,side*1.35),Vector3(10.73,.28,.27),JADE,Kit.PAINT)
		m.box(Vector3(0,4.63,side*1.35),Vector3(10.68,.11,.3),GOLD,Kit.METAL)
	m.box(Vector3(0,4.99,0),Vector3(10.6,.18,3.94),TILE,Kit.PAINT)

static func _lantern(m: Kit, p: Vector3):
	m.taper(p,.16,.18,.37,RED,Kit.LIGHT)
	m.taper(p+Vector3.UP*.16,.64,.37,.37,Color("ef6134"),Kit.LIGHT)
	m.taper(p+Vector3.UP*.8,.16,.37,.18,RED,Kit.LIGHT)
	for y in [0.,.89]:
		m.taper(p+Vector3.UP*y,.09,.23,.23,GOLD,Kit.METAL)
	m.taper(p-Vector3.UP*.33,.33,.08,.03,GOLD,Kit.PAINT)
	m.taper(p+Vector3.UP*.94,.51,.023,.023,RED,Kit.METAL)

func span(body: Node3D):
	if not gates:
		var m := Kit.new()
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
				m.taper(p+Vector3.UP*.54,4.06,.41,.39,RED,Kit.PAINT)
				for y in [.54,3.66,4.36]:
					m.taper(p+Vector3.UP*y,.12,.45,.45,GOLD,Kit.METAL)
				for tier in 3:
					var length := 1.24+.73*tier
					m.box(p+Vector3.UP*(3.93+.29*tier),Vector3(length,.23,.78),JADE if tier==1 else RED,Kit.PAINT)
					m.box(p+Vector3.UP*(4.06+.29*tier),Vector3(.67,.18,length),GOLD,Kit.METAL)
				_lantern(m,Vector3(2.52*side,3.25,-1.38*bank))
				m.beam(p+Vector3.UP*3.12,Vector3(2.34*side,4.73,0),.19,.22,RED)
			for j in 9:
				m.box(Vector3((j-4)*.48,4.22,0),Vector3(.34,.34,.17),GOLD,Kit.METAL,Basis(Vector3.BACK,PI*.25))
			m.box(Vector3(0,4.22,-.12*bank),Vector3(1.52,.68,.11),JADE,Kit.PAINT)
		m.pose = Transform3D.IDENTITY
		for side in [-1.,1.]:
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

func hall(parent: Node3D, bank: float):
	if not landing:
		var m := Kit.new()
		for side in [-1.,1.]:
			for j in 5:
				var x: float = side*(3.3+j*2.)
				m.box(Vector3(x,2.26,0),Vector3(1.7,2.69,.21),TILE,Kit.GLASS)
				for k in 4:
					m.box(Vector3(x+(k-1.5)*.39,2.26,.143),Vector3(.055,2.66,.065),GOLD,Kit.METAL)
				for y in [1.34,2.78,3.26]:
					m.box(Vector3(x,y,.144),Vector3(1.77,.06,.09),GOLD,Kit.METAL)
			for x in [3.3,9.3]:
				_lantern(m,Vector3(x*side,2.76,.89))
		for i in 23:
			m.box(Vector3(i*1.1-12.1,4.12,.62),Vector3(.15,.19,1.51),RED,Kit.PAINT)
		m.box(Vector3(0,4.24,.63),Vector3(26.,.16,1.63),JADE,Kit.PAINT)
		m.box(Vector3(0,4.14,1.42),Vector3(26.,.095,.08),GOLD,Kit.METAL)
		landing = m.bake()
	var node := Kit.place(parent,landing,"FerryScreens",98.)
	node.position.z = 24.76*bank
	node.rotation.y = PI if bank>0 else 0.
