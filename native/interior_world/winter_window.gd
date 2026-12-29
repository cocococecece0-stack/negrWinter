extends RefCounted
## The outer street skin is single sided and stays under the district owner.
## Split only the apartment lining. Keep the full, sealed PR92 collision.
const Kit=preload("res://native/architecture_mesh.gd")
const CREAM=Color("d7c6ac")
const BRASS=Color("b39559")
const OAK=Color("724937")

static func opening(room: Node3D, shell: Kit, tint: Color):
	var barrier:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(8,6,.25)
	collision.shape=shape
	barrier.add_child(collision)
	barrier.position=Vector3(0,3,-3.5)
	room.add_child(barrier)
	for side in [-1.,1.]:
		shell.box(Vector3(2.51*side,3,-3.5),Vector3(2.98,6,.25),tint,Kit.PAINT)
	shell.box(Vector3(0,.473,-3.5),Vector3(2.04,.946,.25),tint,Kit.PAINT)
	shell.box(Vector3(0,4.182,-3.5),Vector3(2.04,3.636,.25),tint,Kit.PAINT)
	var pane:=QuadMesh.new()
	pane.size=Vector2(2.04,1.418)
	var glass:=StandardMaterial3D.new()
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.49,.63,.69,.119)
	glass.roughness=.105
	glass.metallic_specular=.59
	pane.material=glass
	var window:=Kit.place(room,pane,"CourtyardGlass",18.)
	window.position=Vector3(0,1.655,-3.524)
	window.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func trim(m: Kit, tint: Color, pleats: int):
	m.box(Vector3(0,.966,-3.313),Vector3(2.2,.08,.46),CREAM,Kit.ASH)
	for x in [-.989,.22,.989]:
		m.box(Vector3(x,1.655,-3.486),Vector3(.07,1.42,.142),OAK,Kit.ASH)
		m.jamb(Vector3(x,1.655,-3.402),Vector3(.085,1.43,.032),CREAM,Kit.ASH)
	for y in [.984,1.979,2.331]:
		m.box(Vector3(0,y,-3.473),Vector3(2.04,.065,.114),CREAM,Kit.ASH)
	m.beam(Vector3(-1.18,2.604,-3.04),Vector3(1.18,2.604,-3.04),.035,.035,BRASS)
	for side in [-1.,1.]:
		m.beam(Vector3(side*1.1,2.604,-3.36),Vector3(side*1.1,2.604,-3.04),.026,.026,BRASS)
		for j in pleats:
			for k in 6:
				var a:=_cloth(side,j,k,pleats)
				var b:=_cloth(side,j+1,k,pleats)
				var c:=_cloth(side,j+1,k+1,pleats)
				var d:=_cloth(side,j,k+1,pleats)
				var dye:=CREAM if k==5 and j%2 else tint
				m.face(a,b,c,d,dye,Kit.CLOTH)
				m.face(d,c,b,a,dye,Kit.CLOTH)
	# Bent brass hooks and a small entry rail, to the left of the sliding door.
	m.box(Vector3(-1.96,1.715,3.321),Vector3(1.44,.13,.07),OAK,Kit.ASH)
	for i in 5:
		var foot:=Vector3(-1.42-i*.267,1.7,3.294)
		var elbow:=foot+Vector3(0,-.048,-.088)
		m.beam(foot,elbow,.023,.023,BRASS)
		m.beam(elbow,elbow+Vector3(0,.051,-.026),.023,.023,BRASS)

static func _cloth(side: float, j: int, k: int, pleats: int) -> Vector3:
	var t:=k/6.
	var u:=float(j)/pleats
	var gather:=sin(PI*pow(t,1.6))
	var width:=.041*pleats*(1.-gather*.52)
	return Vector3((1.043-u*width)*side,2.60-1.66*t-.024*t*sin(5.*u),-3.012+.04*cos(j*PI)+.032*gather)
