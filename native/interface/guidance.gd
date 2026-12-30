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
var zones:=[]
var graph_builds:=0
var path_builds:=0
var trims:=0
var deviations:=0
var local_route:=PackedVector2Array()
var snap_from:=Vector2.INF

# The existing overlay accepts local rectangles. Country closures (e.g. the
# eastern dam) lie outside the local charts and already use world metres.
static func exclusions(closures:Array) -> Array:
	var result:=[]
	for box:Rect2 in closures:
		var local:=false
		for f in 4:
			if Nav.G.LIMIT[f].intersects(box):
				local=true
				result.append(Rect2(box.position+G.xz(G.SHIFT[f]),box.size))
		if not local and G.WORLD.intersects(box): result.append(box)
	return result

static func intersects(a:Vector2,b:Vector2,box:Rect2) -> bool:
	if not Rect2(a,Vector2.ZERO).expand(b).grow(.01).intersects(box): return false
	# Separating axes are X, Z (above) and the edge normal.
	var normal:=(b-a).orthogonal()
	return absf(normal.dot(box.get_center()-a))<=normal.abs().dot(box.size)*.5


static func denied(a:Vector2,b:Vector2,boxes:Array,car:bool) -> bool:
	for box:Rect2 in boxes:
		if intersects(a,b,box.grow(1.2 if car else .5)): return true
	if car:
		# Transverse links along the canal lead to ferry queues and lamp
		# posts. Keep both pedestrian banks and all five actual crossings.
		if a.y==b.y and absf(a.y-G.SHIFT[2].z)==17. and G.CITY[2].has_point(a): return true
		for q in [a,(a+b)*.5,b]:
			if G.margin(q,3)<12. or q.x>6885.: return true
	return false

func prepare_graph(manager,closures:Array,car:bool):
	var next:=[manager.signals==255,manager.canal_open(),manager.noctis_open(),closures,car]
	if graph and next==rules: return
	rules=next.duplicate(true)
	build(manager)
	graph_builds+=1
	zones=exclusions(closures)
	journey.clear()
	if not car and not closures: return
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

# The graph can be close in plan and inaccessible in the world. Never snap
# across a closed entrance, a building, the canal or up a steep bank.
func access(a:Vector2,b:Vector2,car:bool) -> String:
	var apron:=1.1 if car else .44
	for zone:Rect2 in zones:
		if intersects(a,b,zone.grow(apron)): return "Проезд закрыт" if car else "Проход закрыт"
	var f:=G.inside(a)
	if f<0:
		var steps:=maxi(1,ceili(a.distance_to(b)))
		var last_y:=G.surface(a)
		for i in range(steps+1):
			var pt:=a.lerp(b,float(i)/steps)
			var y:=G.surface(pt)
			if y<G.SEA+.04: return "Вода · выберите берег"
			if absf(y-last_y)>(.39 if car else .72): return "Крутой берег · выберите дорогу"
			last_y=y
		return ""
	if f==3: return ""
	var u:=a-G.xz(G.SHIFT[f])
	var v:=b-G.xz(G.SHIFT[f])
	if f==0 and intersects(u,v,Rect2(-5.6,-6.45,11.2,7.55).grow(apron)): return "Здание · выберите подъезд"
	for k in Nav.G.cover(Rect2(u,Vector2.ZERO).expand(v).grow(48.),f):
		if f==2 and k.y==0:
			for side in [-50.,3.7]:
				if intersects(u,v,Rect2(k.x*100.+side,-10.3,46.3,20.6).grow(apron)):
					return "Канал · выберите мост"
		var tile:=Nav.G.tile(k)
		for i in range(0,tile.size(),Nav.G.STRIDE):
			if tile[i+7]<Nav.G.P.Use.CARGO and intersects(u,v,Nav.G.footprint(tile,i).grow(apron)):
				return "Здание · выберите подъезд"
	return ""

func calculate(c,manager,q:Vector2,target:Vector2,car:bool):
	var reach=manager.country
	var dest:=G.inside(target)
	var frame:int=reach.frame
	world.clear()
	path_builds+=1
	snap_from=q
	instruction=""
	error="Нет проезда" if car else "Нет открытого пути"
	if not G.WORLD.has_point(target) or dest>=0 and not reach.allowed(dest): return
	if car and (dest==3 or frame==3 and not reach.outside):
		error="Ноктис · только пешком"
		return
	if car and not destination.is_finite() and c.gps.floor_y>2:
		error="Ярус · только пешком"
		return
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
	if reach.outside or car:
		var reason:=access(q,road[0],car)
		if reason:
			error=reason
			return
	if dest<0 or car:
		var reason:=access(target,road[-1],car)
		if reason:
			error=reason
			return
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

# Keep a monotonically advancing cursor on the first few edges. Bound
# progress by travelled distance so nearby parallel roads do not skip a turn.
func advance(q:Vector2,car:bool) -> bool:
	if world.size()<2: return false
	var radius:=5.4 if car else 2.1
	var budget:=q.distance_to(last)+radius
	if budget>30.: return false
	var best:=radius
	var cut:=-1
	var projected:=Vector2.ZERO
	var along:=0.
	for i in range(1,mini(world.size(),9)):
		var a:=world[i-1]
		var b:=world[i]
		var pt:=Geometry2D.get_closest_point_to_segment(q,a,b)
		var d:=q.distance_to(pt)
		if d<best and along+a.distance_to(pt)<=budget:
			cut=i-1
			projected=pt
			best=d
		along+=a.distance_to(b)
		if along>budget: break
	if cut<0: return false
	if cut>0: world=world.slice(cut)
	world[0]=projected
	trims+=1
	return true

func guide(c,manager):
	var reach=manager.country
	var car:bool=reach.driving() or c.gps.method==DRIVE
	var target:=destination
	var delta:=G.xz(G.SHIFT[reach.frame])
	if not target.is_finite() and car and c.pin.is_finite():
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
	# A sector rebuild, weather event or wheel bounce does not invalidate
	# a surveyed GT path. Approach solids still invalidate a local walk.
	var key:=[target,reach.frame,reach.outside,c.gps.floor_y if not destination.is_finite() else 0]
	if not reach.outside and not car: key.append(c.serial)
	var fresh:=key!=journey or not last.is_finite()
	if fresh or last.distance_to(q)>(1.6 if car else .95):
		if fresh or not advance(q,car):
			if not fresh and world: deviations+=1
			if fresh or world or q.distance_to(snap_from)>5.:
				calculate(c,manager,q,target,car)
		last=q
		journey=key
		var info:=Nav.directions(world)
		elapsed_m=info[0]
		cue=info[1]
		local_route=PackedVector2Array()
		for step in world: local_route.append(step-delta)
	c.route=local_route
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
