extends "res://native/xinhai_garden_roofs.gd"
## An open teahouse on the original pairs of stone benches.
var pendants: Array[Transform3D] = []

# Keep the drops measured from the original lintel or rail. Store their local
# frames with the cached pavilion so a second visit needs no geometry rebuild.
func lantern(p: Vector3, drop: float):
	var knot := p-Vector3.UP*drop
	taper(knot,drop,.018,.018,BLACK,ASH,6)
	pendants.append(pose*Transform3D(Basis(Vector3.UP,p.x*.13),knot))

func _arch(p: Vector3):
	# Moon lintel. Lowest edge stays above the whole traversable lane.
	for i in 18:
		var u := (i-9)*PI/18.
		var v := (i-8)*PI/18.
		var a := p+Vector3(sin(u)*5.78,cos(u)*1.82,0)
		var b := p+Vector3(sin(v)*5.78,cos(v)*1.82,0)
		beam(a,b,.21,.24,VERMILION,ASH)
		for s: float in [-1.,1.]:
			var shift := Vector3(0,.05,.127*s)
			strip(a+shift,b+shift,.045,Vector3.BACK*s,GOLD)
		if i!=0 and absf(a.x)>1.8:
			var h := p.y+2.04-a.y
			box(a+Vector3.UP*h*.5,Vector3(.11,h,.13),TEAK,ASH)
	box(p+Vector3.UP*2.06,Vector3(12.54,.31,.32),TEAK,ASH)
	for s: float in [-1.,1.]:
		lantern(p+Vector3(4.38*s,1.16,.37),.23)
		lantern(p+Vector3(3.65*s,1.41,.37),.18)

func _pillar(p: Vector3, height: float):
	Craft.lathe(self,p,[Vector2(0,.39),Vector2(.11,.39),Vector2(.18,.3),Vector2(.31,.34),Vector2(.47,.24)],IVORY,STONE,12)
	taper(p+Vector3.UP*.42,height-.42,.246,.204,VERMILION,ASH,12)
	for y: float in [.45,.6,height-.54]:
		taper(p+Vector3.UP*y,.081,.257,.26,GOLD,METAL,12)
	bracket(p+Vector3.UP*(height-.48))

func _tea_counter():
	# Existing 4.8 x 3.4 planter stone is the cabinet plinth.
	box(Vector3(0,.842,0),Vector3(4.74,.17,3.42),TEAK,ASH)
	box(Vector3(0,.94,1.22),Vector3(4.77,.055,.87),BLACK,ASH)
	for j in 3:
		var p := Vector3(1.39*(j-1),.97,1.18)
		box(p,Vector3(1.15,.034,.64),GOLD,PARQUET)
		Craft.tea(self,p+Vector3(-.16,.02,-.052),j)
		fine_detail = true
		for k in 2:
			var q := p+Vector3(.319,.02,.145-.31*k)
			Craft.lathe(self,q,[Vector2(0,.07),Vector2(.13,.109),Vector2(.138,.088),Vector2(.036,.06)],IVORY,PAINT,10)
			taper(q+Vector3.UP*.104,.001,.079,.002,TEAK,PAINT)
		fine_detail = false
	for y: float in [1.,1.61,2.25]:
		box(Vector3(0,y,-.64),Vector3(4.58,.084,.48),TEAK,ASH)
		for i in 8:
			if int(y*3.+i)%5==2: continue
			var p := Vector3(.53*(i-3.5),y+.04,-.64)
			var tint: Color = [IVORY,JADE,VERMILION][(i+int(4.*y))%3]
			Craft.lathe(self,p,[Vector2(0,.13),Vector2(.27,.171),Vector2(.37,.094),Vector2(.406,.001)],tint,PAINT)
			taper(p+Vector3.UP*.36,.049,.125,.123,GOLD,METAL)
			fine_detail = true
			for h: float in [.083,.231]:
				var r := .131+h*.15
				taper(p+Vector3.UP*h,.023,r,r+.004,GOLD,METAL)
			box(p+Vector3(0,.168,.155),Vector3(.093,.118,.018),IVORY,PARQUET)
			fine_detail = false
	for x: float in [-2.19,0.,2.19]:
		box(Vector3(x,1.63,-.64),Vector3(.09,1.41,.38),BLACK,ASH)
	box(Vector3(0,3.64,.96),Vector3(3.52,.86,.16),JADE,PARQUET)
	lettering("ЧАЙНАЯ",Vector3(0,3.64,1.06),2.97,.47,IVORY,LIGHT)
	for x: float in [-1.98,1.98]:
		lantern(Vector3(x,4.55,1.09),.78)

func pavilion() -> ArrayMesh:
	lod_error = .038
	roof(Vector3(-20,5.35,0),7.33,7.52,3.24,2.54)
	for s: float in [-1.,1.]:
		var axis := Basis(Vector3.UP,PI*.5*s)
		pose = Transform3D(axis,Vector3(-20+6.*s,0,0))
		_arch(Vector3(0,2.84,0))
		pose = Transform3D(Basis(Vector3.UP,PI if s>0. else 0.),Vector3(-20,0,7.*s))
		for dx: float in [-6.,6.]:
			_pillar(Vector3(dx,.79,1.22),4.08)
		box(Vector3(0,4.82,1.25),Vector3(13.19,.34,.38),TEAK,ASH)
		box(Vector3(0,4.55,1.27),Vector3(12.7,.17,.33),JADE,PARQUET)
		for j in 9:
			var x := (j-4)*1.27
			box(Vector3(x,4.16,1.28),Vector3(.64,.64,.117),TEAK,ASH,Basis(Vector3.BACK,PI*.25))
			box(Vector3(x,4.16,1.28),Vector3(.49,.49,.132),GOLD,PARQUET,Basis(Vector3.BACK,PI*.25))
		if s>0.: _tea_counter()
		else:
			for dx: float in [-1.99,1.99]: lantern(Vector3(dx,4.46,1.19),.48)
		# Square end kiosks, each with an open side looking into the garden.
		for dx: float in [-12.,12.]:
			var at := Vector3(dx,4.14,0)
			roof(at,3.12,2.51,1.49,.91,SLATE)
			for x: float in [-1.87,1.87]:
				_pillar(Vector3(dx+x,.784,1.15),3.06)
			box(at+Vector3(0,-.38,1.18),Vector3(4.8,.23,.26),TEAK,ASH)
			lantern(at+Vector3(0,-.44,1.43),.42)
	pose = Transform3D.IDENTITY
	# The electrical sign and its active indicator stay in front of the case.
	for s: float in [-1.,1.]:
		box(Vector3(-20+s*1.24,1.39,-1.31),Vector3(.134,2.96,.46),TEAK,ASH)
	box(Vector3(-20,1.42,-1.511),Vector3(2.41,2.99,.053),TEAK,ASH)
	for y: float in [.18,2.54]:
		box(Vector3(-20,y,-1.549),Vector3(2.43,.106,.067),GOLD,PARQUET)
	roof(Vector3(-20,3.04,-1.31),1.72,.79,.69,1.03)
	for j in 11:
		box(Vector3(-25.+j,5.09,0),Vector3(.172,.191,12.4),TEAK,ASH)
	var pavilion_mesh := bake()
	pavilion_mesh.set_meta("pendants",pendants)
	return pavilion_mesh
