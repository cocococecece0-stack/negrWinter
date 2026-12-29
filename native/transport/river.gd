extends RefCounted
## Moving interiors in local metres. Use the existing Xinhai photo finish,
## separate clear sheets and moving shapes only where there are openings.
const K = preload("res://native/xinhai_joinery.gd")
const Shell = preload("carriage.gd")
const BRONZE := Color("c8874a")
const WALNUT := Color("96613e")
const INK := Color("203843")
const LAMP := Color("ffe8b1")
const PANE := Color("588c8e")

static func _glass(root: Node3D, panes: K, limit: float):
	var seal := StandardMaterial3D.new()
	seal.albedo_color = Color(.15,.32,.35,.245)
	seal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	seal.cull_mode = BaseMaterial3D.CULL_DISABLED
	seal.roughness = .091
	seal.metallic = .21
	var mesh := K.place(root,panes.bake(),"Laminated",limit)
	mesh.material_override = seal
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _side(panes: K, x: float, low: float, high: float, start: float, end: float):
	panes.face(Vector3(x,low,start),Vector3(x,low,end),Vector3(x,high,end),Vector3(x,high,start),PANE,K.GLASS)

static func express(line):
	var car: Node3D = line.car
	var shell := Shell._body(car,"ExpressShell")
	Shell._box(shell,Vector3(0,-.153,0),Vector3(3.16,.31,9.98))
	Shell._box(shell,Vector3(0,2.9,0),Vector3(3.15,.23,9.98))
	var trim := K.new()
	var panes := K.new()
	trim.lod_error = .054
	for side: float in [-1.,1.]:
		Shell._box(shell,Vector3(0,1.38,side*4.91),Vector3(3.,2.79,.13))
		trim.box(Vector3(.46*side,.012,0),Vector3(.047,.009,9.61),BRONZE,K.METAL)
		trim.box(Vector3(side*.46,2.774,0),Vector3(.087,.029,9.28),LAMP,K.LIGHT)
		for end: float in [-1.,1.]:
			_side(panes,side*1.519,.881,2.396,end,4.85*end)
			Shell._box(shell,Vector3(side*1.47,1.38,2.94*end),Vector3(.15,2.8,3.88))
			trim.box(Vector3(side*1.384,.928,2.93*end),Vector3(.096,.056,3.86),WALNUT,K.ASH)
			trim.box(Vector3(side*1.377,2.287,2.93*end),Vector3(.074,.067,3.86),INK,K.METAL)
			trim.beam(Vector3(.796*side,.055,end*1.17),Vector3(.796*side,2.351,end*1.17),.047,.047,BRONZE)
			for index in 4:
				var z := end*(1.42+.958*index)
				trim.box(Vector3(.04*side,.012,z),Vector3(.87,.008,.014),INK,K.METAL)
				trim.box(Vector3(1.384*side,.52,z),Vector3(.042,.689,.025),INK,K.METAL)
		# The front screen is curved on the authored pilot. Follow its
		# original sections, preserving the sightline above the lower band.
		for k in 12:
			var u := (k-6.)/6.
			var v := u+1./6.
			var a := Vector3(1.56*u,.86,.11+.52*(1.-u*u))*Vector3(side,1.,side)
			var b := Vector3(1.56*v,.86,.11+.52*(1.-v*v))*Vector3(side,1.,side)
			var scale := Vector3(.96,1.,.6)
			var offset := Vector3(0,.58,5.*side)
			var rise := Vector3.UP*1.06
			panes.face(a*scale+offset,b*scale+offset,b*scale+offset+rise,a*scale+offset+rise,PANE,K.GLASS)
	trim.box(Vector3(0,.005,0),Vector3(1.551,.009,9.55),Color("4c5154"),K.PAINT)
	trim.fine_detail = true
	for k in 16:
		trim.box(Vector3(0,2.779,(k-7.5)*.548),Vector3(.771,.033,.022),INK,K.METAL)
	var fit := K.place(car,trim.bake(),"Aisle",39.)
	fit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass(car,panes,48.)
	for gate in line.gates:
		var sheet := K.new()
		var leaf := Shell._body(gate,"Leaf")
		for side in [-1.,1.]:
			_side(sheet,1.656*side,.88,2.2,-.44,.44)
			Shell._box(leaf,Vector3(1.66*side,1.146,0),Vector3(.076,2.3,.999))
		_glass(gate,sheet,32.)

static func ferry(port):
	var cabin := Shell._body(port.boat,"LaunchShell")
	Shell._box(cabin,Vector3(0,-.121,0),Vector3(3.82,.136,4.37))
	Shell._box(cabin,Vector3(0,2.76,0),Vector3(3.92,.159,3.74))
	var trim := K.new()
	var panes := K.new()
	trim.lod_error = .069
	var cloth: Color = port.PALETTE[port.index].darkened(.18)
	for s: float in [-1.,1.]:
		Shell._box(cabin,Vector3(1.61*s,.638,0),Vector3(.61,1.383,3.27))
		_side(panes,1.794*s,1.31,2.41,-1.57,1.57)
		# Sloped panel backs follow the original continuous seat cushions.
		for j in 5:
			var z := (j-2)*.604
			var position := Vector3(1.693*s,1.064,z)
			trim.box(position,Vector3(.113,.409,.565),cloth,K.CLOTH,Basis(Vector3.BACK,-s*.146))
			trim.beam(position+Vector3(.013*s,.207,-.28),position+Vector3(.013*s,.207,.28),.034,.036,BRONZE)
		for end: float in [-1.,1.]:
			var seat := Vector3(1.365*s,.786,1.524*end)
			trim.taper(seat,.414,.035,.028,BRONZE,K.METAL)
			trim.beam(seat+Vector3.UP*.41,seat+Vector3(.392*s,.41,0),.053,.046,WALNUT,K.ASH)
			var post := Vector3(.931*s,-.04,1.996*end)
			trim.taper(post,1.243,.056,.036,BRONZE,K.METAL)
			for h in [.41,1.14]:
				trim.beam(post+Vector3.UP*h,Vector3(1.802*s,h,1.637*end),.046,.044,WALNUT,K.ASH)
			Shell._box(cabin,Vector3(1.374*s,.506,1.801*end),Vector3(.924,1.15,.168))
		trim.box(Vector3(1.806*s,2.417,0),Vector3(.082,.057,3.19),INK,K.METAL)
		trim.box(Vector3(1.797*s,1.878,0),Vector3(.066,1.13,.049),BRONZE,K.METAL)
		trim.box(Vector3(.704*s,-.043,0),Vector3(.033,.008,3.95),BRONZE,K.METAL)
	trim.fine_detail = true
	for i in 11:
		trim.box(Vector3(0,2.464,(i-5)*.296),Vector3(1.654,.055,.067),WALNUT,K.ASH)
	var fit := K.place(port.boat,trim.bake(),"DeckRails",35.)
	fit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass(port.boat,panes,32.)
