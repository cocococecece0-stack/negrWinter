extends "res://native/xinhai_joinery.gd"
## Six structural bays, with reveals measured back from the outer wall.
## Build once on streaming the lock. The port owns its own first six metres.
const IRON := Color("282e30")
const BRASS := Color("c59858")
const TILE_RED := Color("ad4731")
const BONE := Color("d1c1a0")
const REED := Color("45635e")
const NIGHT := Color("ffcf87")
const PANE := Color("344a51")
const PITCH := 26./6.

func build(plan: int, floors: int, open: bool, tiers: Array, flank: float, bank: float) -> Dictionary:
	var groups := {}
	lod_error = .063
	var wall: Color = {3:Color("e69267"),5:Color("f1dcc0"),4:Color("b9c0b6")}.get(plan,Color("bd7757"))
	var brick := plan==3 or plan==0
	var kind := BRICK if brick else STONE
	var height := floors*3.15
	for side in 4:
		var basis := Basis(Vector3.UP,side*PI*.5)
		var front := side==0
		var bays := 6 if side%2==0 else 5
		var span := 26. if bays==6 else 20.
		pose = Transform3D(basis,basis.z*(10. if bays==6 else 13.))
		if front and not open:
			_market(wall,kind,plan)
			_blade(8.6 if plan==3 else -8.6,plan==3)
			groups["Arcade"] = _take()
		var start := 2 if front or open else 0
		# Window walls sit behind the projecting piers and floor edges.
		for i in bays:
			var w := span/bays
			var x := (i+.5)*w-span*.5
			var loggia := front and (i+plan)%3==0 and plan!=5
			var offset := -1.02 if loggia else (-.5 if brick else -.36)
			var pier := .82 if brick else (.25 if plan==4 else .48)
			var y := start*3.15
			var tall := height-y
			# A single pier spans the seam between adjacent bays. Returns
			# follow the individual reveal depths. No buried dividing faces.
			var edge := x-w*.5
			var front_width := pier*.5 if i==0 else pier
			_panel(Vector3(edge+(pier*.25 if i==0 else 0.),0,0),front_width,y,height,wall,kind)
			if i==bays-1: _panel(Vector3(x+w*.5-pier*.25,0,0),pier*.5,y,height,wall,kind)
			for s: float in [-1.,1.]:
				var lip := Vector3(x+s*(w-pier)*.5,y,0)
				var d := Vector3.BACK*offset
				var up := Vector3.UP*tall
				if s<0.: face(lip,lip+d,lip+d+up,lip+up,wall,kind)
				else: face(lip+d,lip,lip+up,lip+d+up,wall,kind)
			for level in range(start,floors):
				var low := level*3.15
				var sill := .24 if loggia or not brick else .77
				var gap := w-pier
				var tint := PANE.lightened(.036*posmod(i*7+level*11+side,5))
				var p := Vector3(x,low,offset)
				var top := .34 if brick else .17
				if front and plan==5 and i in [1,2,4,5] and level<floors-1:
					_oriel(Vector3(x,low,0),gap,tint,(i+level*3)%16)
					if level==floors-2:
						# The topmost bay meets a recessed window, not another bay.
						var a := Vector3(x-gap*.5,low+2.98,0)
						var b := a+Vector3.RIGHT*gap
						var d := Vector3.BACK*offset
						face(a,b,b+d,a+d,BONE,STONE)
					continue
				_window(p,gap,sill,3.15-top,tint,posmod(i+level*7+side*3+plan,16))
				# Soffit and sill share their depth with the reveal.
				_panel(Vector3(x,low,0),gap,-.3 if open and brick and not front and level==2 else -top,sill,wall if brick else REED,kind if brick else METAL)
				for h in [sill,3.15-top]:
					var a := p+Vector3(-gap*.5,h,0)
					var b := a+Vector3.RIGHT*gap
					var d := Vector3.BACK*(-offset)
					if h==sill: face(a,a+d,b+d,b,BONE,STONE)
					else: face(a,b,b+d,a+d,IRON,METAL)
				if front or level<4:
					for j in [-1,0,1]:
						fine_detail = j!=0
						var u := p+Vector3(j*gap*.25,0,.012)
						_panel(u,.056,sill,3.15-top,IRON,METAL)
					fine_detail = false
					_panel(p+Vector3.BACK*.019,gap,2.31,2.38,IRON,METAL)
				if loggia and level%2==plan%2:
					_balcony(x,low,gap)
		if front:
			for i in 7:
				var x := (i-3)*PITCH
				jamb(Vector3(x,(height+6.3)*.5,.155),Vector3(.22,height-6.3,.31),BONE if brick else REED,STONE if brick else METAL)
				if plan==4:
					for d in [-.8,.8]:
						if absf(x+d)<13.:
							jamb(Vector3(x+d,(height+6.3)*.5,.34),Vector3(.12,height-6.3,.7),BRASS,METAL)
		groups[["Front","East","Rear","West"][side]] = _take()
	# Projecting courses must survive even when the eye is behind a wall.
	for side in 4:
		var basis := Basis(Vector3.UP,side*PI*.5)
		var span := 26. if side%2==0 else 20.
		pose = Transform3D(basis,basis.z*(10. if side%2==0 else 13.))
		for h in [6.3,height]:
			box(Vector3(0,h,.04),Vector3(span+.57,.32,.7),BONE)
		# Keep both corner returns even with the neighbouring face culled.
		var foot := 6.3 if open or side==0 else 0.
		if open and brick and side!=0:
			_panel(Vector3.ZERO,span,5.96,6.,wall,kind)
		var depth := .5 if brick else .36
		var up := Vector3.UP*(height-foot)
		for s: float in [-1.,1.]:
			var a := Vector3(s*span*.5,foot,0)
			var b := a-Vector3.BACK*depth
			if s>0.: face(a,b,b+up,a+up,wall,kind)
			else: face(b,a,a+up,b+up,wall,kind)
		# Back the last reveal up to the coping at the roofline.
		box(Vector3(0,height-.18,-.52),Vector3(span,.38,1.1),BONE)
	pose = Transform3D.IDENTITY
	box(Vector3(0,height-.07,0),Vector3(26,.14,20),IRON,METAL)
	if not open: box(Vector3(0,6.16,9.54),Vector3(26,.28,1.45),BONE)
	if open: box(Vector3(0,6.15,0),Vector3(26,.3,20),BONE)
	var z := (-1. if plan%2 else 1.)*4.*(-bank)
	var depth := 2.8+plan%3
	box(Vector3(flank*13.65,height*.5,z),Vector3(1.3,height,depth),wall,kind)
	for i in floors:
		box(Vector3(flank*14.31,i*3.15+1.7,z),Vector3(.09,2.15,depth*.52),PANE,GLASS)
	groups["Shell"] = _take()
	for tier in tiers:
		_lantern(tier,height,flank,plan,bank)
	groups["Roof"] = _take()
	return groups

func _take() -> ArrayMesh:
	var mesh := bake()
	vertices.clear()
	normals.clear()
	colors.clear()
	finishes.clear()
	indices.clear()
	distant.clear()
	return mesh

# A triangular gable or oriel cheek needs only the first triangle.
func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, kind: int):
	super.face(a,b,c,d,tint,kind)
	if c==d:
		indices.resize(indices.size()-3)
		if lod_error>0. and not fine_detail: distant.resize(distant.size()-3)

func _window(p: Vector3, w: float, low: float, high: float, tint: Color, room: int):
	# Encode the four UV corners before interpolation. A single surface
	# shares the same finish stream with stone, hardware and neon.
	var first := finishes.size()
	_panel(p,w,low,high,tint,11+room)
	for k in 4: finishes[first+k].y = [2.,3.,1.,0.][k]

func _panel(p: Vector3, w: float, low: float, high: float, color: Color, kind: int):
	var a := p+Vector3(-w*.5,low,0)
	var b := a+Vector3.RIGHT*w
	var d := Vector3.UP*(high-low)
	face(a,b,b+d,a+d,color,kind)

func _balcony(x: float, y: float, gap: float):
	var p := Vector3(x,y,1.02)
	box(p+Vector3(0,.06,-.97),Vector3(gap+.22,.2,2.16),BONE)
	for j in [-1,0,1]:
		var edge := p+Vector3(j*gap*.5,.69,0)
		box(edge,Vector3(.055,1.13,.06),IRON,METAL)
		if j: box(edge+Vector3(0,.52,-.51),Vector3(.083,.08,1.1),IRON,METAL)
	for h in [.32,1.21]:
		box(p+Vector3.UP*h,Vector3(gap,.075,.09),IRON,METAL)
	fine_detail = true
	for j in 19: _panel(p+Vector3((j-9)*gap*.05,0,0),.035,.32,1.21,IRON,METAL)
	fine_detail = false

func _market(wall: Color, kind: int, plan: int):
	var trim := Color("86472e") if plan==3 else REED
	for i in 7:
		var x := (i-3)*4.3
		box(Vector3(x,2.32,1.54),Vector3(.34,4.65,.41),IRON,METAL)
		for h in [.21,4.41]:
			box(Vector3(x,h,1.54),Vector3(.48,.42,.55),BONE)
		box(Vector3(x,3.15,0),Vector3(.67,6.3,1.05),wall,kind)
		for s in [-1,1]:
			if absf(x+s)<13.:
				beam(Vector3(x,3.65,1.54),Vector3(x+s*.91,4.58,1.54),.105,.14,BRASS)
	for i in 6:
		var x := (i-2.5)*4.3
		var foot := Vector3(x,0,-.51)
		_window(foot,4.3,0.,3.47,PANE,i%2)
		_panel(foot,4.3,3.47,6.3,PANE,GLASS)
		# Recessed oak shopfront, two doors and transom.
		for u in [-1.78,-.88,0.,.88,1.78]:
			jamb(foot+Vector3(u,1.72,.075),Vector3(.095,3.44,.16),trim,ASH)
			if u==0.:
				for sign_x in [-1.,1.]:
					taper(foot+Vector3(.145*sign_x,.9,.24),.67,.026,.026,BRASS,METAL)
		for y in [.17,2.59,3.44]:
			var h := .165 if y<1. else .0575
			var a := foot+Vector3(-1.835,y,.185)
			var b := a+Vector3.RIGHT*3.67
			var v := Vector3.UP*h
			var d := Vector3.FORWARD*.18
			face(a-v,b-v,b+v,a+v,trim,ASH)
			face(a+v,b+v,b+v+d,a+v+d,trim,ASH)
			face(b-v,a-v,a-v+d,b-v+d,trim,ASH)
		for j in [-1,1]:
			var p := foot+Vector3(j*1.32,.44,.19)
			for shelf in 3:
				box(p,Vector3(.81,.047,.25),BRASS,METAL)
				taper(p+Vector3.UP*.025,.32,.11,.176,BONE if shelf!=1 else REED,STONE,10)
				taper(p+Vector3.UP*.345,.14,.176,.066,BONE if shelf!=1 else REED,STONE,10)
				p.y += .66
		var hub := Vector3(x,3.47,.54)
		for n in 16:
			var a := Vector3(cos(n*PI/16.),sin(n*PI/16.),0)
			var b := Vector3(cos((n+1)*PI/16.),sin((n+1)*PI/16.),0)
			var u := hub+a*1.81
			var v := hub+b*1.81
			var d := Vector3.FORWARD*1.05
			face(u,v,v+d,u+d,wall.darkened(.36),kind)
			face(u,hub+a*2.12,hub+b*2.12,v,BONE.darkened(.036*(n%3)),STONE)
			face(hub+a*2.12,Vector3(x+a.x*2.16,6.29,.54),Vector3(x+b.x*2.16,6.29,.54),hub+b*2.12,wall,kind)
			if n%2==0:
				strip(hub+d*.91,u+d*.91,.06,Vector3.BACK,BRASS)
		box(hub+Vector3(0,-.5,-.77),Vector3(3.48,.54,.14),IRON,ASH)
		# Cove under the arch. The dark backing stops light leaking over signage.
		box(hub+Vector3(0,-.017,-.43),Vector3(3.58,.12,.97),trim,ASH)
		box(hub+Vector3(0,-.09,-.24),Vector3(3.29,.036,.075),NIGHT,LIGHT)
		var name: String = ["RIVER PRESS","JIN   TEA","STUDIO  09","LINEN","TIDAL BOOKS","PORCELAIN"][(i+plan)%6]
		lettering(name,hub+Vector3(0,-.5,-.686),2.94,.27,NIGHT)
		var canvas := TILE_RED if plan==3 else Color("276459")
		box(Vector3(x,4.91,.83),Vector3(4.27,.105,2.29),canvas,CLOTH,Basis(Vector3.RIGHT,.26))
		for j in 12:
			var p := Vector3(x+(j-5.5)*.355,4.6,1.949)
			_panel(p,.356,-.24-.05*sin(j*PI*.5),.07,canvas if j%4!=0 else BONE,CLOTH)
		box(Vector3(x,4.47,1.02),Vector3(3.28,.07,.12),NIGHT,LIGHT)

func _lantern(t: Array, roof: float, flank: float, plan: int, bank: float):
	var p := Vector3(t[0]*(-bank),roof+t[3]*3.15,0)
	var w := float(t[1])
	var depth := float(t[2])
	var h := float(t[4])*3.15
	var cap := p+Vector3.UP*(h-1.45)
	box(p+Vector3.UP*(h-1.45)*.5,Vector3(w,h-1.45,depth),PANE,GLASS)
	for j in int(t[4]):
		box(p+Vector3.UP*j*3.15,Vector3(w+.55,.28,depth+.55),BONE)
	for j in 9:
		for s: float in [-1.,1.]:
			jamb(p+Vector3(w*(j*.125-.5),(h-1.45)*.5,s*depth*.5),Vector3(.16,h-1.45,.39),BRASS,METAL)
	# Folded glass clerestory, solid gable cheeks and ridge seams.
	for j in 3:
		var a := cap+Vector3(w*(j/3.-.5),0,depth*.5)
		var b := a+Vector3.RIGHT*w/3.
		var peak := a+Vector3(w*.23,1.45,0)
		var d := Vector3.FORWARD*depth
		face(a,b,peak,peak,REED,METAL)
		face(b+d,a+d,peak+d,peak+d,REED,METAL)
		face(a,peak,peak+d,a+d,IRON,METAL)
		face(peak,b,b+d,peak+d,PANE,GLASS)
		beam(peak,peak+d,.125,.125,BRASS)
		beam(a,peak,.13,.13,BONE)
		beam(b,peak,.13,.13,BONE)
	taper(cap+Vector3(flank*w*.36,-.1,-depth*.32),2.32,.42,.29,IRON,METAL,12)

func _oriel(p: Vector3, w: float, tint: Color, room: int):
	# The corner panes turn continuously around the reading bays. The
	# opening replaces the entire flat pane and its mullions.
	var last := Vector3(-w*.5,0,0)
	for j in 5:
		var u := (j+1)*.4-1.
		var next := Vector3(u*w*.5,0,.83*(1.-u*u))
		var a := p+last
		var b := p+next
		var v := Vector3.UP
		var first := finishes.size()
		face(a+v*.24,b+v*.24,b+v*2.98,a+v*2.98,tint,11+room)
		for k in 4: finishes[first+k].y = [2.,3.,1.,0.][k]
		face(a-v*.17,b-v*.17,b+v*.24,a+v*.24,REED,METAL)
		face(a+v*2.98,b+v*2.98,p+v*2.98,p+v*2.98,BONE,STONE)
		face(b-v*.17,a-v*.17,p-v*.17,p-v*.17,IRON,METAL)
		_oriel_rail(a+v*.245,b+v*.245,.071,.09,BRASS)
		_oriel_rail(a+v*2.27,b+v*2.27,.06,.065,IRON)
		jamb(a+v*1.6,Vector3(.073,2.77,.08),IRON,METAL)
		last = next

func _oriel_rail(a: Vector3, b: Vector3, width: float, depth: float, tint: Color):
	# The inner half lies inside an opaque pane. Fold the exterior strip
	# around the corner with end caps at the two exposed jambs.
	var n := (b-a).normalized().cross(Vector3.UP)*depth*.5
	var v := Vector3.UP*width*.5
	face(a+n-v,b+n-v,b+n+v,a+n+v,tint,METAL)
	fine_detail = true
	face(a+n+v,b+n+v,b+v,a+v,tint,METAL)
	face(b+n-v,a+n-v,a-v,b-v,tint,METAL)
	if a.z==0.: face(a-v,a+n-v,a+n+v,a+v,tint,METAL)
	if b.z==0.: face(b+n-v,b-v,b+v,b+n+v,tint,METAL)
	fine_detail = false

func _blade(x: float, tea: bool):
	var old := pose
	var p := Vector3(x,8.89,1.63)
	for y in [-1.62,1.62]:
		box(p+Vector3(0,y,-.65),Vector3(.14,.13,2.16),IRON,METAL)
		beam(p+Vector3(0,y,-1.56),p+Vector3(0,y+.63,-.45),.072,.085,IRON)
	box(p,Vector3(.32,4.65,1.21),TILE_RED if tea else REED,PAINT)
	for s: float in [-1.,1.]:
		pose = old*Transform3D(Basis(Vector3.UP,s*PI*.5),p+Vector3(s*.166,0,0))
		for dx in [-.547,.547]:
			box(Vector3(dx,0,0),Vector3(.045,4.53,.05),BRASS,METAL)
		var title := "ЧАЙ" if tea else "ШЁЛК"
		for j in title.length():
			var y := ((title.length()-1)*.5-j)*1.03
			var start := indices.size()
			lettering(title[j],Vector3(0,y,.045),.81,.76,NIGHT)
			distant.append_array(indices.slice(start))
		for y in [-2.16,2.16]:
			_panel(Vector3(0,y,.021),1.06,-.028,.028,NIGHT,LIGHT)
	pose = old

static func shades() -> ArrayMesh:
	var m := preload("res://native/xinhai_joinery.gd").new()
	m.box(Vector3(0,4.85,10.83),Vector3(25.8,.104,2.29),IRON,METAL,Basis(Vector3.RIGHT,.26))
	for j in 7:
		# The top is inside the canopy and the bottom is below grade.
		var a := Vector3((j-3)*4.3,0,11.54)
		var x := Vector3.RIGHT*.17
		var z := Vector3.BACK*.205
		var up := Vector3.UP*4.635
		for s: float in [-1.,1.]:
			var b := a+s*(z-x)
			var c := a+s*(z+x)
			var d := a+s*(x-z)
			m.face(b,c,c+up,b+up,IRON,STONE)
			m.face(c,d,d+up,c+up,IRON,STONE)
	return m.bake(true)
