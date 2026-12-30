extends RefCounted
## Local +Z points toward the canal or the cross street. The ridge sits on
## the outermost parapet, away from the six existing central roof lanterns.
const K = preload("res://native/architecture_mesh.gd")
const F = preload("res://native/facades/builder.gd")
const LACQUER = Color("7e3223")
const CELADON = Color("37615c")
const WOOD = Color("51382a")
const COPPER = Color("bb8347")
const IRON = Color("394649")
const TILE = Color("2e484e")
const STONE = Color("b9ad96")
const BLUE = Color("355d6e")

static func zone(z: int) -> int:
	return 1 if z<=-2 else 2 if z>=2 else 0

static func cap(region: int, second: bool) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .16
	preload("res://native/urban_art/roofscape.gd").canal(m,region,second)
	if region==2:
		# Paired or continuous sawtooth service lights. Clerestories
		# slope back into the building. The long side is rolled flashing.
		for i in (3 if second else 2):
			var x := i*5.-6.8
			var a := Vector3(x,-.07,10.07)
			var b := a+Vector3.RIGHT*5.
			var c := a+Vector3(3.8,2.74 if second else 1.92,0)
			var d := Vector3.FORWARD*1.36
			m.face(a,b,c,c,IRON,K.METAL)
			m.face(b+d,a+d,c+d,c+d,IRON,K.METAL)
			m.face(a,c,c+d,a+d,STONE,K.METAL)
			m.face(c,b,b+d,c+d,BLUE,K.GLASS)
			m.beam(a,c,.12,.21,COPPER,K.OXIDE)
			m.beam(c,b,.13,.22,IRON)
		return m.bake()
	var w := 9.66 if second else 6.92
	var color := CELADON if region else LACQUER
	for i in 9:
		var a := Vector3(2.*w*(i/9.-.5),0.,10.)
		var b := a+Vector3.RIGHT*(2.*w/9.)
		var l := a+Vector3.UP*(1.43+.98*pow(absf(a.x/w),4.))+Vector3.BACK*1.24
		var r := b+Vector3.UP*(1.43+.98*pow(absf(b.x/w),4.))+Vector3.BACK*1.24
		var u := Vector3(0,2.66,9.51)
		var l2 := u+Vector3.RIGHT*a.x*.88
		var r2 := u+Vector3.RIGHT*b.x*.88
		m.face(l,r,r2,l2,TILE,K.TILE)
		m.face(l2,r2,r,l,WOOD,K.ASH)
		m.beam(l,r,.157,.19,COPPER)
		if i%2==0:
			m.beam(a.lerp(b,.5)-Vector3.UP*.12,a.lerp(b,.5)+Vector3.UP*2.61,.265,.29,color,K.ASH)
			m.beam(a.lerp(b,.5)+Vector3.UP*.62,l.lerp(r,.5),.19,.18,WOOD,K.ASH)
		m.fine_detail = true
		m.beam(l,l2,.079,.093,TILE,K.TILE)
		m.fine_detail = false
	m.jamb(Vector3(0,2.56,9.95),Vector3(1.85*w,.28,.73),color,K.ASH)
	if region==1:
		m.jamb(Vector3(0,.72,10.),Vector3(w*1.76,.83,.34),CELADON,K.PAINT)
	return m.bake()

static func ribs(region: int) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .13
	for side in [0,2]:
		m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		if region==2:
			for k in range(-3,4):
				var x := 4.3*k
				m.jamb(Vector3(x,5.,10.27),Vector3(.28,10.,.79),IRON,K.METAL)
				m.jamb(Vector3(x,5.,10.69),Vector3(.55,10.,.14),STONE,K.OXIDE)
				if k%2==0:
					for j in 2:
						var p := Vector3(x-1.98,j*5.,10.79)
						m.beam(p,p+Vector3(3.96,5.,0),.19,.18,COPPER,K.OXIDE)
						m.beam(p+Vector3.RIGHT*3.96,p+Vector3.UP*5.,.19,.18,IRON)
			continue
		for i: int in [-2,0,2]:
			var x := i*4.28
			var h := 9.95 if i==0 else 8.51
			for hand in [-1.,1.]:
				m.jamb(Vector3(x+hand*1.89,h*.5,10.42),Vector3(.29,h,.95),STONE if not region else WOOD,K.ASH if region else K.STONE)
			for j in 4:
				var y := (j+1)*h*.248
				m.jamb(Vector3(x,y,10.56),Vector3(4.91,.133,1.31),CELADON if region else COPPER,K.METAL)
				m.fine_detail = true
				m.jamb(Vector3(x,y+.118,11.24),Vector3(4.98,.078,.166),TILE,K.TILE)
				m.fine_detail = false
	return preload("res://native/urban_art/returns.gd").finish(m,12+region,2)

# Street additions go in the existing facade draw, anchored to the column
# pitch. The lower 3.05 m stay completely open around each working door.
static func sign(m: F, x: float, plan: int, bay: int):
	var style := (bay+plan)%4
	var origin := Vector3(x,4.04,1.54)
	var color := [LACQUER,CELADON,WOOD,IRON][style] as Color
	m.fine_detail = true
	for hand in [-1.,1.]:
		var seat := origin+Vector3(hand*2.12,0.,0.)
		m.beam(seat,seat+Vector3(-hand*.73,.61,0),.122,.164,color,F.ASH)
		m.jamb(seat+Vector3(-hand*.23,.46,.06),Vector3(.717,.173,.46),color,F.ASH)
		m.jamb(seat+Vector3(-hand*.216,.332,.06),Vector3(.411,.126,.38),COPPER,F.BRONZE)
	if style==1:
		for j in range(-3,4):
			var p := origin+Vector3(j*.41,.21,.055)
			for s in [-1.,1.]:
				m.strip(p+Vector3(0,.266*s,0),p+Vector3(.205,0,0),.047,Vector3.BACK,WOOD,F.ASH)
				m.strip(p+Vector3(.205,0,0),p+Vector3(.41,.266*s,0),.047,Vector3.BACK,WOOD,F.ASH)
	elif style==0:
		for j in range(-2,3):
			var p := origin+Vector3(j*.596,-.07,.15)
			m.box(p,Vector3(.565,.862,.037),color,F.CLOTH,Basis(Vector3.RIGHT,-.07))
			m.medallion(p+Vector3(0,.064,.042),.31)
	elif style==2:
		m.box(origin+Vector3(0,.118,0),Vector3(3.14,.53,.18),WOOD,F.ASH)
		m.lettering(["LOTUS","WHARF","TEA HOUSE","WEAVE","ATELIER","RIVER INK"][plan],origin+Vector3(0,.12,.106),2.73,.286,COPPER,F.BRONZE)
	else:
		m.jamb(origin+Vector3(0,.36,.04),Vector3(3.44,.14,.176),IRON,F.METAL)
		for k in 7:
			m.jamb(origin+Vector3((k-3)*.51,.16,.02),Vector3(.057,.36,.125),COPPER,F.BRONZE)
	m.fine_detail = false
