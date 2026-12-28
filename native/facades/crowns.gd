extends "res://native/facades/builder.gd"
## Facing outward from each existing setback. The tier origins and silhouettes
## still use the floor counts sent to the canal reflection.
const SLATE := Color("455556")
const JADE := Color("35645b")
const GOLD := Color("a17c48")
const PALE := Color("b9ac95")
const FRAME := Color("37474a")
const RED := Color("7b3526")
const GLAZING := Color("485b60")
const LIGHTING := Color("e2af70")
const DRIP := [Vector2(0,-.136),Vector2(.215,-.099),Vector2(.242,-.037),Vector2(.245,.012),Vector2(0,.074)]

func _parapet(at: Vector3, sx: float, sz: float, height: float, colour: Color):
	# Thin return, outward lip, inward coping. No hidden mass under the roof.
	for i in 4:
		var rot := Basis(Vector3.UP,i*PI*.5)
		var w := sx if i%2==0 else sz
		var depth := sz if i%2==0 else sx
		pose = Transform3D(rot,at+rot.z*(depth*.5))
		jamb(Vector3(0,height*.5,-.062),Vector3(w,height,.205),colour,STONE)
		face(Vector3(w*.5,0,-.16),Vector3(-w*.5,0,-.16),Vector3(-w*.5,height,-.16),Vector3(w*.5,height,-.16),FRAME,METAL)
		fine_detail = true
		strip_course(-w*.5,w*.5,height,-.159,DRIP,GOLD,BRONZE)
		for k in range(1,ceili(w/3.)):
			var x := k*3.-w*.5
			strip(Vector3(x,0,.05),Vector3(x,height,.05),.037,Vector3.BACK,FRAME)
		fine_detail = false
	pose = Transform3D.IDENTITY

func _pavilion(at: Vector3, outer: Vector2, inner: Vector2, lift: float):
	# A double-curved hip. Adjacent roof planes meet at exactly the same
	# points. Tile V runs down the pitch, U follows the changing eave width.
	for side in 4:
		var rot := Basis(Vector3.UP,side*PI*.5)
		pose = Transform3D(rot,at)
		var lip := outer if side%2==0 else Vector2(outer.y,outer.x)
		var ridge := inner if side%2==0 else Vector2(inner.y,inner.x)
		var length := Vector2(lip.y-ridge.y,lift).length()
		var runs := 10 if lip.x>6. else 6
		var previous_row := []
		var soffit := 0
		for i in runs:
			var row := []
			var u := i*2./runs-1.
			var v := (i+1)*2./runs-1.
			for j in 3:
				var t := j/3.
				var t1 := (j+1)/3.
				var a := _hip(lip,ridge,lift,u,t)
				var b := _hip(lip,ridge,lift,u,t1)
				var c := _hip(lip,ridge,lift,v,t1)
				var d := _hip(lip,ridge,lift,v,t)
				fine_detail = true
				row.append(vertices.size())
				tiled(a,b,c,d,SLATE,PackedVector2Array([Vector2(a.x,t*length),Vector2(b.x,t1*length),
					Vector2(c.x,t1*length),Vector2(d.x,t*length)]))
				fine_detail = false
				if i==0: beam(a+Vector3.UP*.11,b+Vector3.UP*.11,.191,.216,JADE,PORCELAIN)
				if j==2:
					face(b-Vector3.UP*.184,c-Vector3.UP*.184,c,b,RED,ASH)
					fine_detail = true
					strip(b-Vector3.UP*.041,c-Vector3.UP*.041,.061,Vector3.BACK,GOLD,BRONZE)
					beam(b-Vector3.UP*.156,c-Vector3.UP*.156,.149,.129,JADE,PORCELAIN)
					fine_detail = false
				if j==0:
					fine_detail = true
					var start := vertices.size()
					if i%2==0:
						soffit = start
					else:
						distant.append_array(PackedInt32Array([soffit,start+2,start+1,soffit,soffit+3,start+2]))
					face(a-Vector3.UP*.16,d-Vector3.UP*.16,_hip(lip,ridge,lift,v,1.)-Vector3.UP*.18,
						_hip(lip,ridge,lift,u,1.)-Vector3.UP*.18,RED,ASH)
				fine_detail = true
				strip(a+Vector3.UP*.024,b+Vector3.UP*.024,.077,Vector3.UP,JADE,PORCELAIN)
				fine_detail = false
			if i%2==1:
				# Coarser pitched strips use the same UVs as the full roof.
				for span in [[0,0],[1,2]]:
					var a: int = previous_row[span[0]]
					var b: int = previous_row[span[1]]+1
					var c: int = row[span[1]]+2
					var d: int = row[span[0]]+3
					distant.append_array(PackedInt32Array([a,c,b,a,d,c]))
			previous_row = row
		taper(Vector3(-lip.x,.658,lip.y),.403,.152,.035,GOLD,BRONZE,8)
	pose = Transform3D.IDENTITY
	face(at+Vector3(-inner.x,lift,inner.y),at+Vector3(inner.x,lift,inner.y),
		at+Vector3(inner.x,lift,-inner.y),at+Vector3(-inner.x,lift,-inner.y),SLATE,CERAMIC_ROOF)

func _hip(lip: Vector2, ridge: Vector2, height: float, u: float, t: float) -> Vector3:
	var edge := ridge.lerp(lip,t)
	return Vector3(edge.x*u,height*(1.-t)*(1.-t)+.69*u*u*u*u*t*t,edge.y)

func _vent(at: Vector3, r: float, h: float):
	taper(at,h*.64,r,r,FRAME,METAL,10)
	taper(at+Vector3.UP*h*.64,h*.36,r,r*.76,PALE,METAL,10)
	taper(at+Vector3.UP*(h-.063),.109,r*.795,r*.818,FRAME,METAL,10)
	fine_detail = true
	for j in 3:
		taper(at+Vector3.UP*(h*.21+j*.147),.052,r*1.076,r*1.073,GOLD,BRONZE,10)
	fine_detail = false

func _industrial(roof: float):
	# North light sawteeth. Seal upright and sloped faces independently.
	for i in 4:
		var x := i*3.85-7.7
		var a := Vector3(x,roof,5.57)
		var b := a+Vector3(3.02,1.82,0)
		var c := a+Vector3.RIGHT*3.85
		var run := Vector3.FORWARD*11.14
		face(a,b,b+run,a+run,FRAME,METAL)
		face(b,c,c+run,b+run,GLAZING,GLASS)
		for j in [-1,1]:
			var o := run if j<0 else Vector3.ZERO
			var crown := b+o
			# Clipped apex gives a finite, closed metal seam.
			var e := crown-Vector3.RIGHT*.039
			var f := crown+Vector3.RIGHT*.039
			if j>0: face(a+o,c+o,f,e,PALE,METAL)
			else: face(c+o,a+o,e,f,PALE,METAL)
		beam(b,b+run,.156,.167,GOLD,BRONZE)
		fine_detail = true
		for k in 9:
			var p := run*(k*.125)+Vector3.UP*.045
			strip(a+p,b+p,.067,Vector3.UP,PALE)
			beam(b+p,c+p,.09,.103,FRAME)
		fine_detail = false

func _lantern(roof: float):
	var at := Vector3.UP*roof
	taper(at,2.985,3.39,2.32,GLAZING,GLASS,12)
	for i in 12:
		var a := (i+.5)*TAU/12.
		var v := Vector3(cos(a),0,sin(a))
		beam(at+v*3.42,at+Vector3.UP*2.98+v*2.34,.156,.152,RED,ASH)
	taper(at+Vector3.UP*2.85,.29,3.51,3.6,GOLD,BRONZE,12)
	taper(at+Vector3.UP*3.12,.65,3.69,2.89,LIGHTING,LIGHT,12)
	taper(at+Vector3.UP*3.76,1.282,3.41,.74,JADE,CERAMIC_ROOF,12)
	taper(at+Vector3.UP*4.89,1.45,.752,.389,GOLD,BRONZE,12)
	taper(at+Vector3.UP*6.328,5.81,.213,.044,FRAME,METAL,8)

func build(plan: int, tiers: Array, roof: float, palette) -> ArrayMesh:
	lod_error = .162
	preload("res://native/facades/street_trade.gd").roof_plant(self,plan)
	_parapet(Vector3.UP*-.31,26.16,20.16,.697,FRAME)
	for t in tiers:
		var cap := Vector3(t[0],(t[3]+t[4])*3.15,0)
		if plan!=4:
			_parapet(cap-Vector3.UP*.2,t[1]+.11,t[2]+.11,.417,PALE if plan%2==0 else FRAME)
	match plan:
		0,5:
			var x := -6. if plan==0 else 8.
			_pavilion(Vector3(x,roof-.08,0),Vector2(5.54,7.19 if plan==0 else 8.46),Vector2(.21,4.95),2.35)
			for j in 3:
				var h := 8.-2.4*j
				var p := Vector3(x+j-1.,roof,0)
				taper(p,h,.128,.076,FRAME,METAL,8)
				taper(p+Vector3.UP*h,.285,.141,.118,LIGHTING,LIGHT,8)
			if plan==0:
				_vent(Vector3(6,3.15,4.9),.74,2.56)
				_vent(Vector3(6,3.15,2.8),.61,2.13)
			else:
				_vent(Vector3(-6,3.15,-3.),.69,2.53)
				_vent(Vector3(-8,3.15,-3.),.62,2.19)
		1:
			for z: float in [-5.8,5.8]:
				beam(Vector3(-1.9,roof-.4,z),Vector3(10,roof-6.16,z),.457,.425,PALE,STONE)
			for x: float in [-7.,6.]:
				var y := roof if x<0. else roof-6.3
				var center := Vector3(x,y,0)
				for i in 8:
					var a := center+Vector3(-3.56*cos(i*PI/8.),1.49*sin(i*PI/8.),6.67)
					var b := center+Vector3(-3.56*cos((i+1)*PI/8.),1.49*sin((i+1)*PI/8.),6.67)
					var run := Vector3.FORWARD*13.34
					face(a,b,b+run,a+run,GLAZING,GLASS)
					var low_a := Vector3(a.x,y-.067,a.z)
					var low_b := Vector3(b.x,y-.067,b.z)
					face(low_a,low_b,b,a,GLAZING,GLASS)
					face(low_b+run,low_a+run,a+run,b+run,GLAZING,GLASS)
					strip(a+Vector3.UP*.046,a+run+Vector3.UP*.046,.071,Vector3.UP,FRAME)
					fine_detail = true
					for k in 6: beam(a+run*k*.2,b+run*k*.2,.117,.124,GOLD,BRONZE)
					fine_detail = false
		2: _industrial(roof)
		3: _lantern(roof)
		4:
			for i in 3:
				var outer := Vector2(tiers[i][1],tiers[i][2])*.5+Vector2(1.72,1.77)
				var inner := Vector2(tiers[i+1][1],tiers[i+1][2])*.5 if i<2 else Vector2(1.1,1.25)
				_pavilion(Vector3.UP*(3.15*(i+1)-.258),outer,inner,1.82 if i==2 else 1.01)
			taper(Vector3.UP*(roof+1.426),.78,1.12,.383,JADE,PORCELAIN,8)
			taper(Vector3.UP*(roof+2.191),2.764,.376,.04,GOLD,BRONZE,8)
	return exterior(palette)
