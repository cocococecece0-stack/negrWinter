extends "res://native/xinhai_joinery.gd"
## Travelling bridge and operator's pedestal. Coordinates are in metres.
## The original Yard.machine owns all motion and the desk owns the hit box.
const BLUE := Color("26465c")
const CHARCOAL := Color("222e36")
const RED := Color("ac432b")
const SAFETY := Color("f5aa2e")
const WHITE := Color("e4e1cc")
const STEEL := Color("85949b")

func tube(a: Vector3,b: Vector3,r: float,c: Color,segments := 8):
	var saved := pose
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else Vector3.UP).normalized()
	pose = saved*Transform3D(Basis(u,axis,u.cross(axis)),a)
	taper(Vector3.ZERO,a.distance_to(b),r,r,c,METAL,segments)
	pose = saved

func wheel(center: Vector3, axis: Vector3, radius: float, width: float, paint: Color):
	var end := axis*(width*.5)
	tube(center-end,center+end,radius,paint,12)
	for s: float in [-1.,1.]:
		var edge := center+end*s
		var v := axis*s
		var u := Vector3.UP*radius
		for j in 6:
			var a := u.rotated(v,TAU*(j+.25)/6.)
			var b := a.rotated(v,TAU/12.)
			face(edge,edge+a,edge+b,edge+b.rotated(v,TAU/12.),paint,METAL)

func hoist() -> ArrayMesh:
	lod_error = .084
	for s: float in [-1.,1.]:
		var x := s*.58
		# Twin deep girders with open webs and an inspection handrail.
		for y: float in [6.29,7.23]:
			box(Vector3(x,y,0),Vector3(.25,.112,13.32),SAFETY,METAL)
		for j in 12:
			var z := -6.54+1.09*j
			var dy := .4 if j%2 else -.4
			beam(Vector3(x,6.76+dy,z),Vector3(x,6.76-dy,z+1.09),.102,.098,RED,METAL)
		box(Vector3(x,6.76,0),Vector3(.135,.86,2.72),SAFETY,METAL)
		box(Vector3(0,6.22,s*6.),Vector3(2.42,.34,.68),RED,METAL)
		for edge: float in [-1.,1.]:
			wheel(Vector3(.87*edge,6.093,s*6.),Vector3.BACK,.16,.57,CHARCOAL)
		box(Vector3(0,6.23,s*3.8),Vector3(1.26,.07,4.73),BLUE,METAL)
		for j in 5:
			var z := s*(1.47+j*1.18)
			box(Vector3(-.69,7.45,z),Vector3(.044,1.31,.044),WHITE,METAL)
		box(Vector3(-.69,8.09,s*3.84),Vector3(.062,.055,4.82),WHITE,METAL)
		box(Vector3(.58,6.178,s*4.14),Vector3(.18,.1,.94),Color("ffc580"),LIGHT)
	box(Vector3(0,6.12,0),Vector3(1.54,.22,2.58),BLUE,METAL)
	wheel(Vector3(0,6.7,0),Vector3.BACK,.39,1.88,STEEL)
	fine_detail = true
	for j in 16:
		tube(Vector3(0,6.7,j*.1-.8),Vector3(0,6.7,j*.1-.774),.404,CHARCOAL,12)
	fine_detail = false
	for s: float in [-1.,1.]:
		for x: float in [-.32,.32]:
			tube(Vector3(x,6.13,s*.84),Vector3(x*.45,4.11,s*1.06),.026,CHARCOAL,6)
		wheel(Vector3(0,4.05,s*1.06),Vector3.RIGHT,.21,.39,STEEL)
		box(Vector3(0,3.99,s*1.06),Vector3(1.97,.16,.23),SAFETY,METAL)
	# Riveted lifting cradle, within the original 2 x 1.1 x 3.2 m envelope.
	box(Vector3(0,3.50,0),Vector3(1.91,.82,3.05),BLUE,METAL)
	for side in 4:
		var length_m := 3.14 if side%2 else 1.98
		pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(0,3.51,0))
		var depth := .962 if side%2 else 1.535
		for y: float in [-.4,.4]:
			box(Vector3(0,y,depth),Vector3(length_m,.113,.104),SAFETY,METAL)
		for edge: float in [-1.,1.]:
			box(Vector3(edge*(length_m*.5-.07),0,depth),Vector3(.117,.86,.102),RED,METAL)
		for j in 3:
			box(Vector3(.31*(j-1),0,depth),Vector3(.148,.619,.027),SAFETY,PAINT,Basis(Vector3.BACK,-.46))
	return bake()
