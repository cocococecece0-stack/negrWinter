extends "res://native/xinhai_garden_roofs.gd"
## Walkable covers follow the original level collision plane. No raised steps
## or rail posts in a gap. Basin rims sit entirely on the solid planters.
const PATH := 12
const WATER := 13
const MIST := Color("9eaa9c")
const BASALT := Color("57716b")
const REED := Color("90a450")
const INK := Color("114443")

func _plane(center: Vector3, width: float, depth: float, tint: Color, kind: int):
	var x := Vector3.RIGHT*width*.5
	var z := Vector3.BACK*depth*.5
	if kind!=WATER:
		face(center-x+z,center+x+z,center+x-z,center-x-z,tint,kind)
		return
	var cols := ceili(width/.58)
	var rows := ceili(depth/.58)
	var dx := x*2./cols
	var dz := z*2./rows
	for i in cols:
		for j in rows:
			var a := center-x-z+dx*i+dz*j
			face(a+dz,a+dz+dx,a+dx,a,tint,kind)

func _rim(p: Vector3, w: float, d: float, h: float):
	for side in 4:
		var span := w if side%2==0 else d
		var dir := Basis(Vector3.UP,PI*.5*side)
		var length := d if side%2==0 else w
		var at := p+dir.z*(length*.5+.017)
		pose = Transform3D(dir,at)
		box(Vector3(0,h*.5-.078,0),Vector3(span+.02,h,.079),BASALT,STONE)
		box(Vector3(0,.063,.043),Vector3(span+.16,.144,.131),SLATE,STONE)
		var count := ceili(span/.84)
		for i in count:
			var size := span/count
			var dx := (i+.5)*size-span*.5
			var tone := .07*sin(dx*7.+p.x+side)
			jamb(Vector3(dx,h*.51-.06,.058),Vector3(size-.015,h-.23,.056),MIST.darkened(.17+tone),STONE)
			box(Vector3(dx,h-.082,0),Vector3(size-.009,.122,.28),IVORY.darkened(.25+tone),STONE)
	pose = Transform3D.IDENTITY

func _bridge(x: float, z: float):
	var p := Vector3(x,-.06,z)
	# A narrow slatted crossing, over dark water visible through the slots.
	# Clear the protruding 125.5 mm plinths on both sides. The path
	# below is at -.067, so leave 4 mm beneath the lowest board top.
	_plane(p-Vector3.UP*.003,.94,3.4,INK,WATER)
	for i in 15:
		var t := (i-7)/7.
		var plank := p+Vector3(0,.009-.01*t*t,(i-7)*.252)
		box(plank,Vector3(.94,.026,.233),TEAK.lightened(.13*absf(sin(i*7.))),ASH)
		fine_detail = true
		for dx: float in [-.39,.39]:
			_plane(plank+Vector3(dx,.014,0),.043,.043,GOLD,METAL)
		fine_detail = false
	for s: float in [-1.,1.]:
		var q := p+Vector3(.79*s,0,0)
		# Planked returns fastened along the outside of the existing planters.
		# Keep the full .94 m central route clear.
		box(q+Vector3(0,.855,0),Vector3(.157,.085,3.32),TEAK,ASH)
		fine_detail=true
		for j in 4:
			var foot:=q+Vector3(0,.893,(j-1.5)*.767)
			for hand:float in [-1.,1.]:
				beam(foot+Vector3(0,0,.186*hand),foot+Vector3(0,.149,0),.042,.042,VERMILION,ASH)
				beam(foot+Vector3(0,.148,0),foot+Vector3(0,.152,.266*hand),.046,.046,TEAK,ASH)
		fine_detail=false
		for j in 5:
			var at := q+Vector3(0,.846,(j-2)*.767)
			taper(at,.42,.084,.073,MIST,STONE,6)
			if j==0 or j==4:
				taper(at+Vector3.UP*.42,.034,.098,.081,IVORY,STONE,8)
			else:
				taper(at+Vector3.UP*.42,.13,.119,.025,IVORY,STONE,6)
			if j<4:
				var a := at+Vector3.UP*(.27-.032*(j-2)*(j-2))
				var b := at+Vector3(0,.27-.032*(j-1)*(j-1),.767)
				beam(a,b,.085,.092,VERMILION,ASH)
				beam(a+Vector3.UP*.048,b+Vector3.UP*.048,.023,.1,GOLD)

func _lily(p: Vector3, seed: int, bloom: bool):
	var leaf := Color("89b550") if seed%2 else Color("4a9254")
	var scale := .29+.126*absf(sin(seed*3.7))
	for j in 7:
		var u := seed+j*PI*.25
		var a := Vector3(cos(u),.04,sin(u))*scale
		var b := Vector3(cos(u+.7854),.04,sin(u+.7854))*scale
		face(p,p+b,p+a,p,leaf.lightened(.056*(j%3)),14)
		fine_detail = true
		strip(p+Vector3.UP*.003,p+a*.88+Vector3.UP*.003,.009,Vector3.UP,REED,14)
		fine_detail = false
	if not bloom: return
	var tip := p+Vector3.UP*(.26+.16*cos(seed))
	taper(p,tip.y-p.y,.017,.012,REED,PAINT,5)
	for j in 7:
		var turn := Basis(Vector3.UP,j*TAU/7.+seed)
		var end := tip+turn*Vector3(.171,.164,0)
		var middle := tip+turn*Vector3(.11,.061,0)
		var edge := turn.z*.057
		face(tip,middle+edge,end,middle-edge,Color("ffd1ca"),14)
		face(tip,middle-edge,end,middle+edge,Color("e86786"),14)
	taper(tip,.104,.053,.009,GOLD,PAINT)

func _leaves(p: Vector3, seed: int):
	for j in 7:
		var a := seed*2.41+j*TAU/7.
		var dir := Vector3(cos(a),0,sin(a))
		var h := .35+.51*absf(sin(seed+j*1.38))
		var edge := Vector3(-dir.z,0,dir.x)*.089
		var mid := p+dir*.25+Vector3.UP*(h*.88)
		var end := p+dir*.53+Vector3.UP*h
		var color := REED.lerp(JADE,absf(sin(a*1.4)))
		fine_detail = j%2==1
		var rib := mid+Vector3.UP*.044
		face(p,mid+edge,end,rib,color,14)
		face(p,rib,end,mid-edge,color.lightened(.12),14)
		face(p,mid-edge,end,mid+edge,color,14)
	fine_detail = false

func court() -> ArrayMesh:
	lod_error = .026
	_plane(Vector3(-22,-.067,0),39.,26.8,MIST,PATH)
	for side: float in [-1.,1.]:
		for x: float in [-29.,-23.,-17.,-11.]:
			_bridge(x,side*7.)
		for j in 5:
			var p := Vector3(-32.+6.*j,0,side*7.)
			if j==2 and side>0.:
				box(p+Vector3.UP*.36,Vector3(4.82,.86,3.421),TEAK,ASH)
				for dx: float in [-2.42,2.42]:
					box(p+Vector3(dx,.365,0),Vector3(.06,.86,3.44),BLACK,PARQUET)
				continue
			_rim(p,4.8,3.4,.89)
			# A submerged planter under the actual root of each bamboo.
			var root := p+Vector3(.71*side,.711,.64*side)
			taper(root,.238,.259,.356,JADE,TILE,10)
			taper(root+Vector3.UP*.209,.064,.38,.367,SLATE,TILE,10)
			taper(root+Vector3.UP*.274,.014,.34,.001,Color.WHITE,15,10)
			_plane(p+Vector3.UP*.791,4.78,3.38,INK,WATER)
			for i in 9:
				var seed := 13*j+i+int(side>0.)
				var center := p+Vector3(-1.83+.452*i,.811+.006*(i%4),sin(seed*2.4)*.91)
				_lily(center,seed,seed%3==0)
			for i in 6:
				var dx := i*.733-1.85
				_leaves(p+Vector3(dx,.8,side*(1.24-.3*absf(cos(i)))),i+j)
	# Stone medallions frame the west approach, leaving the centre inlaid.
	for x: float in [-35.8,-29.,-11.]:
		for i in 32:
			var turn := Basis(Vector3.UP,i*TAU/32.)
			var center := Vector3(x,-.056,0)
			var next := Basis(Vector3.UP,(i+1)*TAU/32.)
			strip(center+turn.x*1.97,center+next.x*1.97,.147,Vector3.UP,JADE,PAINT)
			strip(center+turn.x*1.81,center+next.x*1.81,.043,Vector3.UP,GOLD,METAL)
			if i%4==0:
				var point := center+turn.x*.96
				face(center,point+turn.z*.33,center+turn.x*1.66,point-turn.z*.33,SLATE,PARQUET)
	return bake()

func nursery() -> ArrayMesh:
	lod_error = .031
	_plane(Vector3(29.,-.067,0),30.,23.,Color("939c88"),PATH)
	for side: float in [-1.,1.]:
		var p := Vector3(32,0,side*6.)
		_rim(p,14.,4.,1.151)
		_plane(p+Vector3.UP*1.035,13.98,3.99,INK,WATER)
		for j in 12:
			var x := j*1.04-5.72
			for k in 3:
				var seed := j*3+k+int(side>0.)
				var q := p+Vector3(x+.24*sin(seed),1.043+.005*(seed%3),k*.97-.94+.19*cos(seed))
				_lily(q,seed,seed%3!=0)
			_leaves(p+Vector3(x,1.034,1.34*side),j)
			if j%2==0: _leaves(p+Vector3(x,1.034,-1.31*side),j+3)
		for s: float in [-1.,1.]:
			var at := p+Vector3(6.65*s,.84,0)
			taper(at,4.77,.348,.305,VERMILION,ASH,10)
			for h: float in [.08,.38,4.08,4.46]:
				taper(at+Vector3.UP*h,.12,.374,.369,GOLD,METAL,10)
			bracket(at+Vector3.UP*4.15)
			lantern(at+Vector3(0,4.51,-1.06*side),.74)
			beam(at+Vector3(0,4.53,0),at+Vector3(0,4.5,-1.2*side),.147,.17,TEAK,ASH)
		# Brass feed lines and valves clear the overhead moving carriage.
		var rung := p+Vector3(0,5.28,-.2*side)
		box(rung,Vector3(13.3,.144,.17),SLATE,PAINT)
		for k in 12:
			box(rung+Vector3(k-5.5,.179,0),Vector3(.121,.26,.105),GOLD,METAL)
		for i in 7:
			var at := p+Vector3(1.8*(i-3),1.087,-1.92*side)
			box(at,Vector3(1.77,.14,.18),SLATE,PAINT)
			taper(at,.177,.072,.084,GOLD,METAL)
	# Turned brass switch rims stay below the live status text.
	box(Vector3(24,.5,-1.35),Vector3(2.059,1.156,.794),TEAK,ASH)
	for h: float in [.04,1.124]:
		box(Vector3(24,h,-1.35),Vector3(2.105,.125,.839),SLATE,PARQUET)
	for s: float in [-1.,1.]:
		box(Vector3(24+1.034*s,.57,-1.35),Vector3(.066,.95,.68),BLACK,PARQUET)
		for i in 5:
			box(Vector3(24+1.073*s,.361+.093*i,-1.35),Vector3(.026,.042,.449),GOLD,METAL)
	box(Vector3(24,.641,-.952),Vector3(2.034,1.12,.084),TEAK,ASH)
	for x: float in [23.47,24.,24.53]:
		pose = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(x,.67,-.899))
		taper(Vector3.ZERO,.051,.17,.14,GOLD,METAL,12)
		taper(Vector3.UP*.051,.014,.14,.002,IVORY,PAINT,12)
		box(Vector3(0,.071,0),Vector3(.028,.025,.201),BLACK,PAINT,Basis(Vector3.UP,x*4.))
	return bake()
