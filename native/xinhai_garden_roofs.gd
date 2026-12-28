extends "res://native/xinhai_joinery.gd"
## Half-width and half-depth in metres. The ridge runs east to west.
const Craft = preload("res://native/xinhai_craft.gd")
const VERMILION := Color("a3442e")
const TEAK := Color("713b26")
const BLACK := Color("372924")
const GOLD := Color("dca759")
const JADE := Color("306861")
const SLATE := Color("244549")
const IVORY := Color("e5d6ac")
const SILK := Color("ff9946")

# t = 0 at the ridge, 1 at the drip edge. Each hip meets both flanks
# exactly, including their corner lift. The soffit uses the same stations.
func _slope(u: float, t: float, w: float, ridge: float, depth: float, height: float) -> Vector3:
	var lift := pow(absf(u),4.)*t*t*.43
	return Vector3(u*lerpf(ridge,w,t),height*(pow(1.-t,2.)+lift),depth*t)

func roof(at: Vector3, w: float, d: float, height: float, ridge: float, tint := JADE):
	var saved := pose
	for side in 4:
		var flank := side%2==0
		var span := w if flank else d
		var depth := d if flank else w-ridge
		var run := ridge if flank else 0.
		var rot := Basis(Vector3.UP,side*PI*.5)
		pose = saved*Transform3D(rot,at+rot.z*(0. if flank else ridge))
		var divs := 12 if flank else 8
		for i in divs:
			var u := 2.*i/divs-1.
			var v := 2.*(i+1)/divs-1.
			for j in 4:
				var a := _slope(u,j*.25,span,run,depth,height)
				var b := _slope(v,j*.25,span,run,depth,height)
				var c := _slope(v,(j+1)*.25,span,run,depth,height)
				var e := _slope(u,(j+1)*.25,span,run,depth,height)
				var gap := Vector3.UP*.19
				face(e,c,b,a,tint,TILE)
				face(c-gap,e-gap,a-gap,b-gap,TEAK,ASH)
				if i==0:
					beam(a+gap*.46,e+gap*.46,.21,.22,SLATE,PAINT)
					if j==3:
						var tip := e+(e-a).normalized()*.58+Vector3.UP*.29
						beam(e,tip,.205,.19,GOLD)
						taper(tip,.31,.115,.014,GOLD,METAL)
				if j==3:
					face(e-gap,c-gap,c,e,SLATE,PAINT)
					strip(e-gap*.77,c-gap*.77,.053,Vector3.BACK,GOLD)
			fine_detail = true
			# Convex ceramic end rolls follow the hip, including the lifted corners.
			if at.y<12.:
				var rolls := maxi(1,roundi(span*2./divs/.24))
				for roll in rolls:
					var u0 := lerpf(u,v,(roll+.5)/rolls)
					var tail := _slope(u0,.86,span,run,depth,height)
					var lip := _slope(u0,1.,span,run,depth,height)+Vector3.BACK*.067
					var w0 := Vector3.RIGHT*.072
					var crown := Vector3.UP*.068
					face(lip-w0,lip+crown,tail+crown,tail-w0,tint,TILE)
					face(lip+crown,lip+w0,tail+w0,tail+crown,tint,TILE)
					face(lip+crown,lip-w0,lip-Vector3.UP*.034,lip+w0,SLATE,TILE)
			var start := _slope(u,.38,span,run,depth,height)
			for k in range(2,5):
				var end := _slope(u,k*.25,span,run,depth,height)
				strip(start-Vector3.UP*.207,end-Vector3.UP*.207,.105,Vector3.DOWN,IVORY,ASH)
				start = end
			fine_detail = false
	pose = saved
	if ridge>.05:
		box(at+Vector3.UP*(height+.08),Vector3(ridge*2.+.29,.23,.29),SLATE,PAINT)
		for s: float in [-1.,1.]:
			var p := at+Vector3(s*ridge,height+.1,0)
			beam(p,p+Vector3(s*.38,.35,0),.18,.21,GOLD)

func bracket(p: Vector3):
	for j in 3:
		var q := p+Vector3(0,j*.158,j*.123)
		box(q,Vector3(.48+.32*j,.16,.31),VERMILION if j!=1 else JADE,ASH)
		fine_detail = true
		for s: float in [-1.,1.]:
			box(q+Vector3(s*(.17+.16*j),.08,0),Vector3(.15,.14,.37),GOLD,METAL)
		fine_detail = false

func lantern(p: Vector3, drop: float):
	var base := p-Vector3.UP*drop
	taper(base,drop,.024,.024,BLACK,ASH,5)
	Craft.lathe(self,base,[Vector2(-.72,.135),Vector2(-.61,.276),Vector2(-.19,.276),Vector2(-.08,.135)],SILK,LIGHT,10)
	for dy: float in [-.8,-.11]:
		taper(base+Vector3.UP*dy,.12,.178,.178,BLACK,ASH)
	fine_detail = true
	for dy: float in [-.58,-.39,-.22]:
		taper(base+Vector3.UP*dy,.021,.284,.284,VERMILION,ASH,10)
	taper(base-Vector3.UP*1.15,.38,.065,.017,VERMILION,PAINT)
	fine_detail = false

func pagoda() -> ArrayMesh:
	lod_error = .048
	# Preserve the train clearance under the suspended gallery.
	box(Vector3(0,14.19,0),Vector3(26,.73,5.1),BLACK,ASH)
	for s: float in [-1.,1.]:
		pose = Transform3D(Basis(Vector3.UP,0. if s>0. else PI),Vector3(0,14.48,2.47*s))
		for h: float in [-.38,.82,3.1]:
			box(Vector3(0,h,0),Vector3(26,.18,.26),GOLD if h<0. else VERMILION,ASH)
		for i in 9:
			var p := Vector3((i-4)*3.19,0,0)
			taper(p,3.17,.161,.135,VERMILION,ASH)
			bracket(p+Vector3.UP*2.76)
			if i%2==0: lantern(p+Vector3(0,3.1,.54),.42)
			if i<8:
				for j in 5:
					box(p+Vector3((j+1)*.53,.37,0),Vector3(.079,.85,.117),JADE,ASH)
		# Deep corbelled lower chord, well above the car roof even at the ends.
		for i in 16:
			var a := Vector3((i-8)*1.61,-.53-.023*(i-8)*(i-8),0)
			var b := Vector3((i-7)*1.61,-.53-.023*(i-7)*(i-7),0)
			beam(a,b,.23,.32,VERMILION,ASH)
			if absf(a.x)>3.: beam(a,Vector3(a.x,-.45,0),.14,.21,TEAK,ASH)
	pose = Transform3D.IDENTITY
	roof(Vector3(0,17.78,0),13.86,3.72,1.53,10.6)
	for level in 4:
		var h := 18.88+3.79*level
		var r := 3.91-.59*level
		box(Vector3(0,h-.04,0),Vector3(r*2.+.74,.35,r*2.+.74),JADE,PAINT)
		box(Vector3(0,h+1.25,0),Vector3(r*2.,2.6,r*2.),VERMILION,ASH)
		for side in 4:
			var turn := Basis(Vector3.UP,side*PI*.5)
			pose = Transform3D(turn,Vector3.UP*h+turn.z*r)
			box(Vector3(0,1.39,.05),Vector3(1.84*r,1.59,.16),Color("db8949"),LIGHT)
			for i in 13:
				var p := Vector3((i-6)*r/6.,0,.162)
				if i%3==0:
					taper(p,2.56,.128,.117,TEAK,ASH)
					if i<12: bracket(p+Vector3.UP*2.22)
				else: box(p+Vector3.UP*1.38,Vector3(.075,1.7,.103),BLACK,ASH)
			for y: float in [.58,1.77,2.21]:
				box(Vector3(0,y,.214),Vector3(2.*r,.091,.072),GOLD,METAL)
		pose = Transform3D.IDENTITY
		roof(Vector3.UP*(h+2.83),r+1.75,r+1.75,2.76 if level==3 else 1.76,0.)
	Craft.lathe(self,Vector3.UP*35.45,[Vector2(0,.58),Vector2(.73,.41),Vector2(.95,.61),Vector2(1.49,.23),Vector2(4.16,.024)],GOLD,METAL,12)
	for j in 5:
		taper(Vector3.UP*(37.+j*.314),.162,.53-j*.071,.15,GOLD,METAL,12)
	return bake()
