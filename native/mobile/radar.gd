extends RefCounted
## North up. One metre is one world XZ unit, shared by both scenes and the local sheet.
const Glass = preload("skin.gd")
const ROAD = Color("c7cec9")
const WALL = Color("646e72")
var blocks: Array[Rect2] = []
var lanes: Array[Vector2] = []
var marks := {}
var route := PackedVector2Array()
var eye := Vector2.ZERO
var target := Vector2.INF
var bearing := 0.
var heading_up := false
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
	span = clampf(105.+absf(game.car.velocity)*2.4,105.,202.) if game.car.occupied else 73.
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
	if heading_up: c.draw_set_transform(p-p.rotated(-bearing),-bearing)
	var k := r/range_m
	c.draw_circle(p,r,Color("32393eea"),true,-1,true)
	if channel:
		for bank in range(-8,10,4): segment(c,p,r-3.,(Vector2(11751,bank)-center)*k,(Vector2(12249,bank)-center)*k,Color("405b71"),4.*k)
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
		segment(c,p,r-3,(route[i-1]-center)*k,(route[i]-center)*k,Color("d59dff"),4.)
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
	c.draw_arc(p,r,0,TAU,72,Color("d1dbd8ba"),2.,true)
	if heading_up: c.draw_set_transform(Vector2.ZERO)
	Glass.text(c,p+Vector2(0,-r+13).rotated(-bearing if heading_up else 0.)-Vector2(14,0),"N",28,16,Glass.PEARL,true)
	var metres := 10. if range_m<130. else 50.
	var line := minf(r*.56,metres*k)
	c.draw_line(p+Vector2(-line/2,r-14),p+Vector2(line/2,r-14),Glass.PEARL,2.)

# Rectangular cartographic view. The same surveyed footprints, landmarks and
# path are used by navigation; only the presentation changes.
const LAND := Color("32383b")
const UNKNOWN := Color("24292e")
const ROOF := Color("697171")
const WATER := Color("405b71")
const STREET_EDGE := Color("181f24")
const STREET := Color("cbd0cc")
const GPS := Color("d59dff")
static func map_line(c:CanvasItem, box:Rect2, a:Vector2, b:Vector2, col:Color, width:float):
	var d := b-a
	var low := 0.
	var high := 1.
	var inner := box.grow(-width*.6)
	if not inner.has_area(): return
	for axis in 2:
		if absf(d[axis])<.00001:
			if a[axis]<inner.position[axis] or a[axis]>inner.end[axis]: return
		else:
			var u := (inner.position[axis]-a[axis])/d[axis]
			var v := (inner.end[axis]-a[axis])/d[axis]
			low=maxf(low,minf(u,v))
			high=minf(high,maxf(u,v))
			if high<low: return
	c.draw_line(a+d*low,a+d*high,col,width,true)

static func pixel(world:Vector2,center:Vector2,box:Rect2,k:float)->Vector2:
	return box.get_center()+(world-center)*k

func map_extra(_c:CanvasItem,_box:Rect2,_center:Vector2,_k:float): pass

func draw_full(c:CanvasItem,box:Rect2,center:Vector2,range_m:float,caption:String):
	var k := minf(box.size.x,box.size.y)*.5/range_m
	c.draw_rect(box,UNKNOWN)
	var origin := pixel(Vector2.ZERO,center,box,k)
	# Only surveyed neighbourhood geometry is drawn, never invented streets.
	var ground := Rect2(origin+(last_build-Vector2(245,245))*k,Vector2(490,490)*k).intersection(box)
	if ground.has_area(): c.draw_rect(ground,LAND)
	if channel:
		var water := Rect2(origin+Vector2(11751,-10)*k,Vector2(498,20)*k).intersection(box)
		if water.has_area(): c.draw_rect(water,WATER)
	for rect in blocks:
		if channel and absf(rect.size.y-20.)<.01: continue
		var footprint := Rect2(origin+rect.position*k,rect.size*k).intersection(box)
		if not footprint.has_area() or footprint.size.x<.8 or footprint.size.y<.8: continue
		c.draw_rect(footprint,ROOF)
		if footprint.size.x>8 and footprint.size.y>8:
			c.draw_rect(footprint.grow(-.6),Color("202831"),false,1.)
	# Outline major roads then fill; all lines use bounded clipping.
	for pass_id in 2:
		for i in range(0,lanes.size(),2):
			var a := pixel(lanes[i],center,box,k)
			var b := pixel(lanes[i+1],center,box,k)
			var main := lanes[i].distance_to(lanes[i+1])>=90
			var width := clampf((9. if main else 4.5)*k,2.,17.)
			map_line(c,box,a,b,STREET_EDGE if pass_id==0 else STREET if main else Color("929c9e"),width+3. if pass_id==0 else width)
	map_extra(c,box,center,k)
	for pass_id in 2:
		for i in range(1,route.size()):
			map_line(c,box,pixel(route[i-1],center,box,k),pixel(route[i],center,box,k),Color("261a35") if pass_id==0 else GPS,8. if pass_id==0 else 4.5)
	var used:Array[Rect2]=[]
	for name in marks:
		var p := pixel(marks[name],center,box,k)
		if not box.grow(-12).has_point(p): continue
		c.draw_circle(p,7.,Color("13191fe8"),true,-1,true)
		Glass.icon(c,"rail" if ("кспресс" in name or "онорельс" in name or "ричал" in name) else ("car" if name=="Pacific GT" else "pin"),p,12.,Color("d2ebec"))
		if range_m>190. or "_" in name or "/" in name: continue
		var label := str(name).left(24)
		var length := minf(180.,maxf(44.,label.length()*7.8))
		var text_box := Rect2(p+Vector2(12,-9),Vector2(length,19))
		if not box.grow(-4).encloses(text_box): continue
		var overlaps := false
		for other in used:
			if other.intersects(text_box): overlaps=true; break
		if not overlaps:
			used.append(text_box)
			c.draw_rect(text_box.grow(1),Color("192127d9"))
			Glass.text(c,text_box.position+Vector2(2,7),label,length-4,13,Color("e5eceb"))
	if target.is_finite():
		var marker := pixel(target,center,box,k)
		if box.grow(-16).has_point(marker):
			c.draw_circle(marker,12.,Color("201731"),true,-1,true)
			c.draw_arc(marker,11.,0,TAU,40,GPS if pin.is_finite() else Glass.GOLD,2.,true)
			Glass.icon(c,"pin",marker,19.,GPS if pin.is_finite() else Glass.GOLD)
	var here := pixel(eye,center,box,k)
	if box.grow(-16).has_point(here):
		var d := Vector2.UP.rotated(bearing)
		var side := d.orthogonal()
		c.draw_circle(here,17.,Color("182632c9"),true,-1,true)
		c.draw_colored_polygon(PackedVector2Array([here+d*14,here-d*9+side*9,here-d*6,here-d*9-side*9]),Color("f5fcff"))
	var north := box.position+Vector2(26,30)
	Glass.text(c,north-Vector2(12,17),"N",24,18,Color("ffffff"),true)
	c.draw_colored_polygon(PackedVector2Array([north+Vector2(0,-3),north+Vector2(-6,14),north+Vector2(6,14)]),Color("e8edf2"))
	var metres := 25. if range_m<90. else (50. if range_m<170. else 100.)
	var a := box.position+Vector2(18,box.size.y-22)
	var b := a+Vector2.RIGHT*metres*k
	c.draw_line(a,b,Color("f2f2e9"),3.,true)
	c.draw_line(a-Vector2(0,5),a+Vector2(0,4),Color("f2f2e9"),2.,true)
	c.draw_line(b-Vector2(0,5),b+Vector2(0,4),Color("f2f2e9"),2.,true)
	Glass.text(c,a-Vector2(0,16),"%d м"%int(metres),110,14,Color("eeeeee"))
	if not caption.is_empty():
		Glass.text(c,box.position+Vector2(55,22),caption.to_upper(),box.size.x-80,18,Color("d2dbdc"))
	c.draw_rect(box,Color("a6b0ab"),false,1.)
