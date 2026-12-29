extends RefCounted
## North up. One metre is one world XZ unit, shared by both scenes and the local sheet.
const Glass = preload("skin.gd")
const ROAD = Color("8a887a")
const WALL = Color("51575a")
var blocks: Array[Rect2] = []
var lanes: Array[Vector2] = []
var marks := {}
var route := PackedVector2Array()
var eye := Vector2.ZERO
var target := Vector2.INF
var bearing := 0.
var span := 83.
var source := Vector2.INF
var last_goal := Vector2.INF
var last_build := Vector2.INF
var layer := -99
var channel := false
var pin := Vector2.INF
var level := 0.
var revision := 0

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func block(b: AABB):
	blocks.append(Rect2(flat(b.position),flat(b.size)))

func avenue(game):
	eye = flat(game.hero.position)
	bearing = -game.yaw
	span = 115. if game.car.occupied else 73.
	var objective = game.goal()
	target = pin if pin.is_finite() else (flat(objective) if objective!=null else Vector2.INF)
	if last_build.distance_to(eye)>28 or layer!=game.stage or revision!=game.city.solids.size():
		last_build = eye
		layer = game.stage
		revision = game.city.solids.size()
		blocks.clear()
		marks.clear()
		lanes = [Vector2(0,-170),Vector2(0,170)]
		for pair in game.city.solids:
			var b: AABB = pair[0]
			if pair[1].visible and b.position.y<2. and b.end.y>.2: block(b)
		for i in 5: marks[game.locations[i]] = flat(game.points[i])
		marks["Pacific GT"] = flat(game.car.position)
		source = Vector2.INF
	if game.car.occupied: marks.erase("Pacific GT")
	else: marks["Pacific GT"]=flat(game.car.position)
	var clearance := 2.6 if game.car.occupied else .65
	path(clearance)

func prepare_grid(_grid: AStarGrid2D,_origin: Vector2,_spacing: float): pass

func path(clearance: float):
	if eye.distance_to(source)<(1.5 if layer<0 else 4.) and target==last_goal: return
	source = eye
	last_goal = target
	route.clear()
	if not target.is_finite() or eye.distance_to(target)>1500.: return
	# Restrict to the local loaded neighbourhood on foot. The original island
	# has its entire building list resident and supports longer journeys.
	var spacing := clampf(eye.distance_to(target)/160.,.32,1.) if layer<0 else clampf(eye.distance_to(target)/120.,2.,8.)
	var origin := (eye.min(target)-Vector2.ONE*32.).snapped(Vector2.ONE*spacing)
	var grid := AStarGrid2D.new()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.cell_size = Vector2.ONE*spacing
	grid.offset = origin
	grid.region = Rect2i(Vector2i.ZERO,Vector2i(((eye.max(target)-origin+Vector2.ONE*32.)/spacing).ceil()))
	grid.update()
	prepare_grid(grid,origin,spacing)
	for rect in blocks:
		var box := rect.grow(clearance+spacing*.25)
		var start := Vector2i(((box.position-origin)/spacing).ceil())
		var end := Vector2i(((box.end-origin)/spacing).floor())+Vector2i.ONE
		var zone := Rect2i(start,end-start).intersection(grid.region)
		if zone.has_area(): grid.fill_solid_region(zone)
	var a := Vector2i(((eye-origin)/spacing).round())
	var b := Vector2i(((target-origin)/spacing).round())
	if grid.is_point_solid(a): return
	var best := INF
	var nearest := b
	if grid.is_point_solid(b):
		if pin.is_finite(): return
		# End on the approach to a solid landmark, never inside its wall.
		var limit := ceili((2.4 if layer<0 else 20.)/spacing)
		for x in range(-limit,limit+1):
			for y in range(-limit,limit+1):
				var test := b+Vector2i(x,y)
				if not grid.is_in_boundsv(test) or grid.is_point_solid(test): continue
				var cost := test.distance_to(b)+test.distance_to(a)*.1
				if cost<best:
					best = cost
					nearest = test
		if best==INF: return
	var raw := grid.get_id_path(a,nearest)
	for i in raw.size():
		if i==0 or i==raw.size()-1 or raw[i]-raw[i-1]!=raw[i+1]-raw[i]:
			route.append(origin+Vector2(raw[i])*spacing)

static func segment(c: CanvasItem,p: Vector2,r: float,a: Vector2,b: Vector2,col: Color,w: float):
	var length := a.distance_to(b)
	if length<.01: return
	var dir := (b-a)/length
	var t := -a.dot(dir)
	var rem := r*r-(a+dir*t).length_squared()
	if rem<=0.: return
	var lo := maxf(0.,t-sqrt(rem))
	var hi := minf(length,t+sqrt(rem))
	if hi>lo: c.draw_line(p+a+dir*lo,p+a+dir*hi,col,w)

func draw(c: CanvasItem,p: Vector2,r: float,center: Vector2,range_m: float):
	var k := r/range_m
	c.draw_circle(p,r,Color("20262be8"),true,-1,true)
	if channel:
		for bank in range(-8,10,4): segment(c,p,r-3.,(Vector2(11751,bank)-center)*k,(Vector2(12249,bank)-center)*k,Color("427e91"),4.*k)
	var near := Rect2(center-Vector2.ONE*range_m,Vector2.ONE*range_m*2)
	for rect in blocks:
		if not rect.intersects(near): continue
		var box := Rect2((rect.position-center)*k,rect.size*k)
		if (box.get_center().abs()+box.size*.5).length()<r:
			if not channel or absf(rect.size.y-20.)>.01: c.draw_rect(Rect2(box.position+p,box.size),WALL)
		else:
			var pts := [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]
			for j in 4: segment(c,p,r-1,(pts[j]-Vector2.ZERO),(pts[(j+1)%4]-Vector2.ZERO),WALL,2.)
	for i in range(0,lanes.size(),2):
		segment(c,p,r-3,(lanes[i]-center)*k,(lanes[i+1]-center)*k,ROAD,clampf(6.*k,2.,8.))
	for i in range(1,route.size()):
		segment(c,p,r-3,(route[i-1]-center)*k,(route[i]-center)*k,Glass.GOLD,4.)
	for name in marks:
		var u: Vector2 = (marks[name]-center)*k
		if u.length()<r-10: c.draw_circle(p+u,4.,Color("9fdfcd"))
	if target.is_finite():
		var u := ((target-center)*k).limit_length(r-13)
		Glass.icon(c,"pin",p+u,24,Glass.GOLD)
	var here := (eye-center)*k
	if here.length()<r-14:
		var d := Vector2.UP.rotated(bearing)
		var s := d.orthogonal()
		c.draw_colored_polygon(PackedVector2Array([p+here+d*14,p+here-d*9+s*9,p+here-d*6,p+here-d*9-s*9]),Color("96d4ff"))
	c.draw_arc(p,r,0,TAU,72,Color("edd6a4ba"),2.,true)
	Glass.text(c,p+Vector2(-14,-r+13),"N",28,16,Glass.PEARL,true)
	var metres := 10. if range_m<130. else 50.
	var line := minf(r*.56,metres*k)
	c.draw_line(p+Vector2(-line/2,r-14),p+Vector2(line/2,r-14),Glass.PEARL,2.)
