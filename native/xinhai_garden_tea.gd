extends "res://native/xinhai_garden_roofs.gd"
## An open teahouse on the original pairs of stone benches.
var pendants: Array[Transform3D] = []
var openings: Array[Transform3D] = []
var pillars: Array[Transform3D] = []
var serving: Transform3D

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
	pillars.append(pose*Transform3D(Basis.from_scale(Vector3(1,height/4.08,1)),p))
	bracket(p+Vector3.UP*(height-.48))

func _tea_counter():
	# The original stone plinth and its solid footprint remain in the yard.
	serving = pose
	var start := finishes.size()
	preload("res://native/streetside/quay.gd").valance(self)
	for i in range(start,finishes.size()):
		if finishes[i].x==CLOTH:
			finishes[i].y = -smoothstep(0.,.72,3.89-vertices[i].y)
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
			openings.append(pose*Transform3D(Basis.IDENTITY,Vector3(x,4.16,1.28)))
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
	pavilion_mesh.set_meta("openings",openings)
	pavilion_mesh.set_meta("counter",serving)
	pavilion_mesh.set_meta("pillars",pillars)
	return pavilion_mesh

static func mount(library, pavilion_node: MeshInstance3D):
	var source := pavilion_node.mesh
	var warm: Array[Color] = [Color(1.,.67,.48),Color(1.,1.,.88),Color(.96,.74,.62)]
	library.place(pavilion_node,"lanterns","Pendant","SilkPendants",source.get_meta("pendants"),warm,16.,59.)
	library.place(pavilion_node,"tea","PiercedDiamond","Openwork",source.get_meta("openings"),warm,14.,54.)
	var lacquer: Array[Color] = [Color(.97,.167,.072),Color(.91,.123,.045)]
	library.place(pavilion_node,"tea","CarvedPost","CarvedPosts",source.get_meta("pillars"),lacquer,18.,76.)
	var base: Transform3D = source.get_meta("counter")
	var counter: Array[Transform3D] = [base]
	var trays: Array[Transform3D] = []
	var pots: Array[Transform3D] = []
	var jars: Array[Transform3D] = []
	var tins: Array[Transform3D] = []
	var cloth: Array[Color] = [Color(.024,.117,.119)]
	var glaze: Array[Color] = [Color(.96,.965,.865),Color(.14,.52,.42),Color(.793,.213,.119)]
	var colours: Array[Color] = []
	var dyes: Array[Color] = []
	for i in 3:
		var p := Vector3(1.39*(i-1),.971,1.18)
		trays.append(base*Transform3D(Basis.IDENTITY,p))
		var kettle := p+Vector3(-.16,.048,-.052)
		pots.append(base*Transform3D(Basis(Vector3.UP,(i-1)*.31),kettle))
	for y: float in [1.,1.61,2.25]:
		for i in 8:
			if int(y*3.+i)%5==2: continue
			var p := Vector3(.53*(i-3.5),y+.042,-.64)
			var jar := base*Transform3D(Basis(Vector3.UP,.18*sin(3.*i+y)),p)
			var tint := glaze[(i+int(4.*y))%3]
			if (int(y*4.)+i)%3==2:
				tins.append(jar)
				dyes.append(tint*Color(.59,.6,.53))
			else:
				jars.append(jar)
				colours.append(tint)
	library.place(pavilion_node,"tea","TeaCase","TeaCounter",counter,cloth,16.,44.)
	library.place(pavilion_node,"tea","ServingTray","Trays",trays,glaze,10.,32.)
	library.place(pavilion_node,"tea","ScholarPot","TeaPots",pots,glaze,10.,32.)
	library.place(pavilion_node,"tea","GlazedJar","TeaCaddies",jars,colours,9.,32.)
	library.place(pavilion_node,"tea","LiddedCaddy","LacquerCaddies",tins,dyes,9.,32.)
