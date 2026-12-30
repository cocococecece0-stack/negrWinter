extends "res://native/country/path.gd"
## UI projection of the country graph. Never edit the transport network or the
## shared city AStars. An anchor outside the graph is not a straight-line leg.
const DRIVE:=4
var rules:=[]
var journey:=[]
var error:=""
var instruction:=""
var elapsed_m:=0.
var cue:=""

static func denied(a:Vector2,b:Vector2,boxes:Array,car:bool) -> bool:
	for box:Rect2 in boxes:
		if Rect2(a,Vector2.ZERO).expand(b).grow(1.2 if car else .5).intersects(box): return true
	if car:
		for q in [a,(a+b)*.5,b]:
			if G.margin(q,3)<12. or q.x>6885.: return true
	return false

func prepare_graph(manager,closures:Array,car:bool):
	var next:=[manager.signals==255,manager.canal_open(),manager.noctis_open(),closures,car]
	if graph and next==rules: return
	rules=next.duplicate(true)
	build(manager)
	journey.clear()
	if not car and not closures: return
	var zones:=[]
	for box:Rect2 in closures:
		# The feed supplies city-local rectangles, not camera coordinates.
		for f in 4:
			if Nav.G.LIMIT[f].intersects(box):
				zones.append(Rect2(box.position+G.xz(G.SHIFT[f]),box.size))
	for id in graph.get_point_ids():
		var q:=graph.get_point_position(id)
		for edge in graph.get_point_connections(id):
			if edge>id and denied(q,graph.get_point_position(edge),zones,car):
				graph.disconnect_points(id,edge)
		if graph.get_point_connections(id).is_empty(): graph.set_point_disabled(id)

# Split a surveyed edge at the orthogonal projection, then restore the
# original adjacency in reverse order. This also handles two pins on one edge.
func anchor(q:Vector2,patch:Array,limit:float) -> int:
	var at:=graph.get_closest_position_in_segment(q)
	if not at.is_finite() or q.distance_to(at)>limit: return -1
	var closest:=graph.get_closest_point(at)
	if closest<0: return -1
	if graph.get_point_position(closest).distance_to(at)<.08: return closest
	var near:=[closest]
	# At a crossing the closest *vertex* can be on the other branch.
	for pass_id in 2:
		for id in near:
			var p:=graph.get_point_position(id)
			if p.distance_squared_to(at)>102.*102.: continue
			for j in graph.get_point_connections(id):
				var v:=graph.get_point_position(j)
				if Geometry2D.get_closest_point_to_segment(at,p,v).distance_to(at)>.06: continue
				var cut:=graph.get_available_point_id()
				graph.add_point(cut,at)
				graph.disconnect_points(id,j)
				graph.connect_points(id,cut)
				graph.connect_points(cut,j)
				patch.append(Vector3i(id,j,cut))
				return cut
		near=graph.get_point_ids()
	return -1

func route(from:Vector2,to:Vector2,src_limit:float,dst_limit:float) -> PackedVector2Array:
	var patch:=[]
	var start:=anchor(from,patch,src_limit)
	var end:=anchor(to,patch,dst_limit)
	var result:=PackedVector2Array()
	if start>=0 and end>=0: result=graph.get_point_path(start,end)
	patch.reverse()
	for edge in patch:
		graph.remove_point(edge.z)
		graph.connect_points(edge.x,edge.y)
	return result

func calculate(c,manager,q:Vector2,target:Vector2,car:bool):
	var reach=manager.country
	var dest:=G.inside(target)
	var frame:int=reach.frame
	world.clear()
	instruction=""
	error="Нет проезда" if car else "Нет открытого пути"
	if not G.WORLD.has_point(target) or dest>=0 and not reach.allowed(dest): return
	if car and (dest==3 or frame==3 and not reach.outside): return
	if not reach.outside and c.altitude>2. and not car:
		error="Сначала спуститесь"
		return
	if dest>=0:
		for box:Rect2 in c.gps.closures:
			if box.grow(1.2 if car else .5).has_point(target-G.xz(G.SHIFT[dest])): return
	if dest<0 and G.surface(target)<=G.SEA:
		error="Вода · выберите берег"
		return
	var terminal:=target
	if dest==3:
		# Route only to the actual entrance. Court and floor logic takes
		# over after crossing the streaming boundary.
		terminal=G.xz(Nav.G.N.HUB+G.SHIFT[3])+Vector2(0,33)
		instruction="До ворот Ноктиса"
	var src_limit:=18. if reach.outside or car else 110.
	var dst_limit:=18. if dest<0 or car else 108.
	var road:=route(q,terminal,src_limit,dst_limit)
	if road.is_empty(): return
	if not car and not reach.outside and frame<3:
		var delta:=G.xz(G.SHIFT[frame])
		var approach:=Nav.approach(frame,q-delta,road[0]-delta,c.blocks)
		if approach.is_empty(): return
		for step in approach: world.append(step+delta)
	elif frame==3 and not reach.outside and q.distance_to(road[0])>4.:
		error="Вернитесь к воротам"
		return
	world.append_array(road)
	if dest>=0 and dest<3 and not car:
		var delta:=G.xz(G.SHIFT[dest])
		var tail:=Nav.approach(dest,road[-1]-delta,target-delta,c.gps.closures)
		if tail.is_empty():
			world.clear()
			return
		for step in tail: world.append(step+delta)
	if car and target.distance_to(road[-1])>3.: instruction="До края дороги"
	error=""

func read_destination(manager):
	var pin=manager.scene.world.progress.get(SLOT)
	if not pin is Array or pin.size()!=3 or typeof(pin[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(pin[1]) not in [TYPE_INT,TYPE_FLOAT] or not pin[2] is String:
		destination=Vector2.INF
		return
	var v:=Vector2(pin[0],pin[1])
	destination=v if G.WORLD.has_point(v) else Vector2.INF
	title=pin[2]

func guide(c,manager):
	var reach=manager.country
	var car:bool=reach.driving() or c.gps.method==DRIVE
	var target:=destination
	var delta:=G.xz(G.SHIFT[reach.frame])
	if not target.is_finite() and car and c.pin.is_finite() and not reach.outside:
		target=c.pin+delta
	if not target.is_finite() or not manager.active or c.aboard:
		world.clear()
		journey.clear()
		if reach.outside and not c.aboard:
			radar(c,manager)
			c.chapter="Межгород"
			c.goal_name=reach.blocked if reach.blocked else "Открыть карту"
			c.target=Vector2.INF
			c.route.clear()
			c.gps.why=""
			c.gps.advice=""
		return
	var q:=G.xz(reach.current())
	if reach.outside:
		radar(c,manager)
		c.chapter="Межгород"
	if destination.is_finite(): c.goal_name=title
	c.target=target-delta
	if not car and not reach.outside and G.inside(target)==reach.frame:
		# Use the real streamed decks, lift and portals for the final walk.
		if c.gps.pending!=c.target: c.gps.select(c.target,0,0)
		c.gps.update(c,manager)
		world.clear()
		for step in c.route: world.append(step+delta)
		journey.clear()
		return
	prepare_graph(manager,c.gps.closures,car)
	var key:=[target,reach.frame,reach.outside,c.serial]
	if key!=journey or last.distance_to(q)>(5. if car else 2.):
		last=q
		journey=key
		calculate(c,manager,q,target,car)
		var info:=Nav.directions(world)
		elapsed_m=info[0]
		cue=info[1]
	c.route=PackedVector2Array()
	for step in world: c.route.append(step-delta)
	c.gps.transfer.clear()
	c.gps.final_walk.clear()
	c.gps.itinerary.clear()
	c.gps.advice=instruction if not error else ""
	c.gps.cue=cue
	c.gps.metres=elapsed_m
	c.gps.why=error
	if world:
		c.target=world[-1]-delta
		c.gps.itinerary.append(["car" if car else "walk",c.route[0],c.route[-1]])
