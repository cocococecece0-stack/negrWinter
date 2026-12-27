extends "res://native/xinhai_shipyard_steel.gd"
## Six 4.3 m structural bays, same piers as the streamer's solid facade.
## Positive Z points into the yard. All the shutters on this frontage are shut.
const SEA := Color("306861")
const CAST := Color("bcbab0")

func build(office: bool) -> ArrayMesh:
	lod_error = .106
	var paint := SEA if office else BLUE
	box(Vector3(0,6.31,.031),Vector3(26.,12.62,.09),CAST)
	for i in 7:
		var x := (i-3)*4.3
		box(Vector3(x,2.33,1.54),Vector3(.31,4.65,.4),CAST)
		box(Vector3(x,.43,1.54),Vector3(.318,.86,.412),paint,OXIDE)
		beam(Vector3(x,3.47,1.54),Vector3(x,4.67,2.43),.114,.114,RED)
		box(Vector3(x,8.86,.34),Vector3(.237,7.46,.55),paint,OXIDE)
		for j in 3:
			box(Vector3(x,.29+.19*j,1.751),Vector3(.316,.075,.032),SAFETY,PAINT)
		if i==6: continue
		var mid := x+2.15
		if (i==1 or i==4) or (office and i%2==0):
			_office(mid,paint)
		else:
			_shutter(mid,paint)
		for y: float in [7.16,10.46]:
			box(Vector3(mid,y,.159),Vector3(4.11,1.92,.136),BLUE,GLASS)
			for j in 4:
				jamb(Vector3(mid+(j-1.5)*1.005,y,.262),Vector3(.069,1.99,.16),STEEL,METAL)
			for a: float in [-1.,1.]:
				box(Vector3(mid,y+.966*a,.361),Vector3(4.12,.097,.61),paint,METAL)
			box(Vector3(mid,y+.32,.29),Vector3(4.09,.069,.159),STEEL,METAL)
			if office:
				for j in 3:
					jamb(Vector3(mid,y+.64-j*.21,.68),Vector3(4.09,.076,.42),WHITE,METAL)
			elif i%3==1:
				beam(Vector3(x,y-.91,.48),Vector3(x+4.3,y+.91,.48),.138,.152,RED)
				beam(Vector3(x,y+.91,.48),Vector3(x+4.3,y-.91,.48),.138,.152,RED)
		box(Vector3(mid,4.55,1.19),Vector3(2.31,.082,.23),WHITE,LIGHT)
	box(Vector3(0,4.81,1.34),Vector3(26.18,.29,2.86),paint,OXIDE)
	box(Vector3(0,4.88,2.792),Vector3(26.19,.262,.106),WHITE,METAL)
	box(Vector3(0,12.51,.48),Vector3(26.26,.32,1.31),paint,OXIDE)
	# Weatherproof steam header, isolators and a return down the end wall.
	for j in 2:
		var y := 8.52+j*.421
		tube(Vector3(-12.96,y,.84),Vector3(12.94,y,.84),.127,RED if j else STEEL)
		for k in 6:
			var x := (k-2.5)*4.3
			tube(Vector3(x-.063,y,.84),Vector3(x+.063,y,.84),.177,CHARCOAL)
		tube(Vector3(12.86-j*.38,4.92,.84),Vector3(12.86-j*.38,y,.84),.128,STEEL)
	# Retain the side elevation where the building meets the station.
	pose = Transform3D(Basis(Vector3.UP,PI*.5 if office else -PI*.5),Vector3(13 if office else -13,0,-10))
	for i in 5:
		var mid := (i-2)*4.
		box(Vector3(mid,6.28,.081),Vector3(3.96,12.56,.21),CAST)
		box(Vector3(mid-1.9,6.28,.219),Vector3(.187,12.56,.43),paint,OXIDE)
		for y: float in [2.74,7.16,10.46]:
			box(Vector3(mid,y,.238),Vector3(3.46,1.74,.086),BLUE,GLASS)
			box(Vector3(mid,y-.912,.313),Vector3(3.61,.126,.47),WHITE,METAL)
			box(Vector3(mid,y,.31),Vector3(.102,1.76,.11),paint,METAL)
	return bake()

func _shutter(x: float, paint: Color):
	box(Vector3(x,2.21,.183),Vector3(3.79,4.42,.152),paint,OXIDE)
	for s: float in [-1.,1.]:
		box(Vector3(x+1.8*s,2.19,.321),Vector3(.162,4.4,.24),CHARCOAL,METAL)
	# Each folded shutter return catches a narrow highlight over a dark joint.
	for j in 14:
		var lip := Vector3(x,.17+j*.304,.285)
		var span := Vector3.RIGHT*1.755
		var fold := Vector3(0,.038,-.029)
		face(lip-span,lip+span,lip+span+fold,lip-span+fold,paint,METAL)
		strip(lip-span,lip+span,.024,Vector3.DOWN,CHARCOAL,METAL)
	fine_detail = true
	for side: float in [-1.,1.]:
		var pivot := Vector3(x+side*1.59,.54,.323)
		tube(pivot,pivot+Vector3.UP*.29,.022,STEEL)
		for h: float in [0.,.29]:
			var end := pivot+Vector3.UP*h
			tube(end,end-Vector3.BACK*.079,.036,CHARCOAL)
	fine_detail = false
	box(Vector3(x,.07,.312),Vector3(3.54,.14,.15),SAFETY,METAL)
	for j in 3:
		box(Vector3(x+(j-1)*1.04,1.874,.322),Vector3(.927,.44,.086),CHARCOAL,METAL)
		box(Vector3(x+(j-1)*1.04,1.874,.375),Vector3(.817,.332,.061),BLUE,GLASS)

func _office(x: float, paint: Color):
	box(Vector3(x,2.17,.169),Vector3(3.98,4.29,.155),paint,OXIDE)
	box(Vector3(x,2.08,.268),Vector3(3.67,1.91,.072),BLUE,GLASS)
	for j in 5:
		box(Vector3(x+(j-2)*.928,1.58,.357),Vector3(.076,3.16,.124),WHITE,METAL)
	box(Vector3(x+1.387,.561,.31),Vector3(.865,1.12,.122),STEEL,METAL)
	box(Vector3(x+1.06,1.163,.52),Vector3(.064,.452,.074),SAFETY,METAL)
	box(Vector3(x,3.14,.392),Vector3(3.99,.185,.48),STEEL,METAL)
