extends RefCounted
## A metric graph, adjoining the original city streets only at surveyed gates.
const G=preload("geo.gd")
const Nav=preload("../interface/navigation.gd")
const SLOT="overland_pin_v1"
var graph:AStar2D
var destination:=Vector2.INF
var world:=PackedVector2Array()
var last:=Vector2.INF
var gates:=[]
var title:=""

func select(scene,q:Vector2,name:String):
	last=Vector2.INF
	world.clear()
	destination=q
	title=name
	if q.is_finite():
		scene.world.progress[SLOT]=[q.x,q.y,name]
	else:
		scene.world.progress.erase(SLOT)
	scene.world.save_world()

func build(manager):
	G.prepare()
	graph=AStar2D.new()
	gates=[true,manager.signals==255,manager.canal_open(),manager.noctis_open()]
	for f in 3:
		if not gates[f]: continue
		var offset:=graph.get_point_count()
		var streets:=Nav.street(f)
		for id in streets.get_point_ids():
			graph.add_point(offset+id,streets.get_point_position(id)+G.xz(G.SHIFT[f]))
		for id in streets.get_point_ids():
			for next in streets.get_point_connections(id):
				if id<next: graph.connect_points(offset+id,offset+next)
	for i in 11:
		if i==5 and not gates[3]: continue
		var prev:=-1
		var path:=G.tracks[i]
		for j in path.size():
			if j%3!=0 and j!=path.size()-1: continue
			var q:=G.xz(path[j])
			var end:=j==0 or j==path.size()-1
			var near:=graph.get_closest_point(q) if end else -1
			var id:=graph.get_point_count()
			graph.add_point(id,q)
			if prev>=0: graph.connect_points(id,prev)
			if near>=0:
				# Last station's previous sample must not mask the junction.
				if j>0:
					var best:=64.
					near=-1
					for m in range(id-(j+2)/3):
						var d:=q.distance_to(graph.get_point_position(m))
						if d<best:
							best=d
							near=m
				if near>=0 and q.distance_to(graph.get_point_position(near))<64.: graph.connect_points(id,near)
			prev=id
	if gates[3]:
		var last_id:=graph.get_closest_point(Vector2(5982,3020))
		for q in [Vector2(5991,3020),Vector2(6000,3020),Vector2(6000,3033)]:
			var id:=graph.get_point_count()
			graph.add_point(id,q)
			graph.connect_points(id,last_id)
			last_id=id

func radar(c,manager):
	var shift:=G.xz(G.SHIFT[manager.country.frame])
	var k:=G.key(c.eye+shift)
	c.lanes.clear()
	c.channel=false
	for x in range(-1,2):
		for z in range(-1,2):
			for e:Vector2i in G.bins.get(k+Vector2i(x,z),[]):
				if e.x>=11: continue
				for j in [0,1]: c.lanes.append(G.xz(G.tracks[e.x][e.y+j])-shift)

func guide(c,manager):
	var reach=manager.country
	var p:=G.xz(reach.current())
	if reach.outside:
		radar(c,manager)
		c.chapter="Межгород"
		c.goal_name=reach.blocked if reach.blocked else "Открыть карту"
		c.route.clear()
		c.target=Vector2.INF
		c.gps.why=""
		c.gps.advice=""
	if not destination.is_finite():
		var pin=manager.scene.world.progress.get(SLOT)
		if not pin is Array or pin.size()!=3 or typeof(pin[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(pin[1]) not in [TYPE_INT,TYPE_FLOAT] or not pin[2] is String: return
		var v:=Vector2(pin[0],pin[1])
		if not G.WORLD.has_point(v): return
		destination=v
		title=pin[2]
	if not manager.active or c.aboard: return
	var delta:=G.xz(G.SHIFT[reach.frame])
	var locks:=[true,manager.signals==255,manager.canal_open(),manager.noctis_open()]
	if not graph or gates!=locks:
		build(manager)
		last=Vector2.INF
	if last.distance_to(p)>8.:
		last=p
		var dest_city:=G.inside(destination)
		var start:=graph.get_closest_point(p)
		var end:=graph.get_closest_point(destination)
		world.clear()
		if (dest_city<0 or gates[dest_city]) and graph.get_point_position(start).distance_to(p)<146.:
			world=graph.get_point_path(start,end)
			if not world.is_empty() and reach.frame<3 and not reach.outside:
				var lead:=Nav.approach(reach.frame,c.eye,world[0]-delta,c.blocks)
				if not lead.is_empty():
					var joined:=PackedVector2Array()
					for q in lead: joined.append(q+delta)
					joined.append_array(world)
					world=joined
	c.target=destination-delta
	c.goal_name=title
	c.route=PackedVector2Array()
	c.gps.transfer.clear()
	c.gps.final_walk.clear()
	c.gps.advice=""
	c.gps.cue="До ближайшего подъезда"
	c.gps.metres=0.
	c.gps.why="Нет открытого пути"
	for i in world.size():
		if i>0: c.gps.metres+=world[i-1].distance_to(world[i])
		c.route.append(world[i]-delta)
	if not world.is_empty():
		c.target=world[-1]-delta
		c.gps.why=""
		if c.gps.metres<9.: c.gps.cue="На месте"
