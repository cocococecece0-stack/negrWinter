extends RefCounted
## Edges join generated street centres. The canal has two separate banks,
## connected only on a bridge or by an explicitly requested boat trip.
const G=preload("geography.gd")
const Radar=preload("../mobile/radar.gd")
const Shift=preload("../transport/exchange.gd")
static var networks: Dictionary={}
var closures:=[]
var itinerary := []
var advice := ""
var why := ""
var method := 0
var transfer := PackedVector2Array()
var final_walk:=PackedVector2Array()
var pending := Vector2.INF
var floor_y := 0
var saved_source := Vector2.INF
var signature := []
var metres := 0.
var cue := ""
var version := 0
signal route_changed(points: PackedVector2Array, legs: Array, reason: String)

static func street(city:int) -> AStar2D:
	if networks.has(city): return networks[city]
	var graph:=AStar2D.new()
	var bounds:Rect2=G.LIMIT[city].grow(-1.)
	var codes:={}
	for k in G.cover(bounds,city):
		var p:=Vector2(k)*100.
		if k==Vector2i.ZERO: continue # The structural building interrupts this junction.
		if city==2 and k.y==0: continue
		# The boundary cells are clipped at the player's world limits.
		p=p.clamp(bounds.position,bounds.end-Vector2.ONE)
		if not bounds.has_point(p): continue
		var id:=codes.size()
		codes[k]=id
		graph.add_point(id,p)
		for n in [k+Vector2i.LEFT,k+Vector2i.UP]:
			if codes.has(n): graph.connect_points(id,codes[n])
	if city==2:
		for x in range(118,123):
			var a:=graph.get_point_count()
			for j in 2:
				var side:=j*2-1
				graph.add_point(a+j,Vector2(x*100.,side*17.))
				graph.connect_points(a+j,codes[Vector2i(x,side)])
				if x>118: graph.connect_points(a+j,a+j-2)
			graph.connect_points(a,a+1)
	networks[city]=graph
	return graph

# Unloaded approach tiles use generator footprints, not the streamed collider
# list. A far leg is recalculated against live solids as the player advances.
static func approach(city:int,a:Vector2,b:Vector2,extra:=[]) -> PackedVector2Array:
	var r:=Radar.new()
	if city==0:
		r.blocks.append(Rect2(-5.6,-1.1,11.2,2.2))
		r.blocks.append(Rect2(-1.7,-6.45,3.4,5.4))
	r.eye=a
	r.target=b
	r.pin=b
	r.blocks.append_array(extra)
	for k in G.cover(Rect2(a,Vector2.ZERO).expand(b).grow(48),city):
		var row:=G.tile(k)
		for i in range(0,row.size(),G.STRIDE):
			if row[i+7]<G.P.Use.CARGO: r.blocks.append(G.footprint(row,i))
		if city==2 and k.y==0:
			r.blocks.append(Rect2(k.x*100-50,-10.3,46.3,20.6))
			r.blocks.append(Rect2(k.x*100+3.7,-10.3,46.3,20.6))
	r.path(.48)
	return r.route

func select(point:Vector2,y:int,mode:int):
	pending=point
	floor_y=y
	method=mode
	signature.clear()
	version+=1

func connection(c,manager,b:Vector2) -> Vector2:
	var city:=G.family(c.region)
	if city==3:
		var n=manager.night_city
		var high:=64 if c.altitude>55 else (32 if c.altitude>22 else 0)
		if not n:
			why="Двор закрыт"
			return Vector2.INF
		var court:=1 if floor_y>0 or b.x>16119. and b.x<16168. and b.y<48. else clampi(roundi((b.x-16000.)/100.),0,2)
		if n.progress<court or floor_y==0 and b.y<0 and n.progress<=court:
			why="Врата закрыты"
			return Vector2.INF
		if floor_y==64 and (n.progress!=4 or (int(manager.scene.world.progress.get(G.Tower.KEY,0))&7)!=7):
			why="Венец закрыт"
			return Vector2.INF
		if high==0 and n.court!=court:
			# Prefer the continuous workshop crossing when both ends exist.
			for i in range(mini(n.court,court),maxi(n.court,court)):
				if n.streets.bridges[i].collision_layer and maxf(c.eye.y,b.y)>45.: continue
				var forward:bool=n.court<court
				advice="Врата · "+G.N.TITLES[n.court+(1 if forward else -1)]
				return G.xz(G.N.HUB+(G.N.EXIT if forward else G.N.BACK))+Vector2(n.court*100,0)
		if floor_y==high: return b
		if not n.tower:
			why="Сначала войдите в Звонницу"
			return Vector2.INF
		var base:=G.xz(n.tower.global_position)
		if high==64:
			advice="Спуск с венца"
			return base+Vector2(0,9)
		if high==32 and floor_y==64:
			advice="Западная арка"
			return base+G.xz(G.Tower.WEST)
		advice="Подъёмник"
		return base+G.xz(G.Tower.LAND)
	if city==1:
		if (floor_y>30)!=(c.altitude>30):
			if manager.chapter.stage<1:
				why="Лифт ещё закрыт"
				return Vector2.INF
			advice="Лифт"
			return G.xz(G.A.HUB+G.A.LIFT)
		if method==3:
			advice="Монорельс · кольцо"
			return G.xz(G.A.HUB+Shift.ENTRY)
	if city!=2: return b
	if method==1:
		var i:=stop(c.eye.y)
		var j:=stop(b.y)
		if i!=j:
			var sign_x:=1 if j>i else -1
			advice="Экспресс · "+G.X.TITLES[i+sign_x]
			for index in range(i,j+sign_x,sign_x): transfer.append(Vector2(12008,G.X.STOPS[index]))
			return Vector2(12008+sign_x*3.4,G.X.STOPS[i])
	if method==2 and c.eye.y*b.y<0:
		var x:=11926.+100.*clampi(roundi(((c.eye.x+b.x)*.5-11926.)/100.),0,3)
		advice="Паром · причал"
		var ramp:=Vector2(x,signf(c.eye.y)*G.Dock.PIER)
		transfer=PackedVector2Array([ramp,Vector2(x,-ramp.y)])
		return ramp
	return b

static func stop(z:float) -> int:
	return 0 if z<-134. else (2 if z>166. else 1)

func update(c,manager):
	var b:Vector2=c.target
	var city:=G.family(c.region)
	var key:=[city,c.serial,c.pin_key,c.aboard,b,version,method,floor_y]
	if city==3 and manager.night_city: key.append(manager.night_city.court)
	if city==1 and manager.chapter: key.append(manager.chapter.stage)
	if city==3 and manager.night_city and manager.night_city.tower: key.append(manager.night_city.tower.bits)
	if key==signature and c.eye.distance_to(saved_source)<1.5 and c.source.is_finite(): return
	if key!=signature: c.source=Vector2.INF
	signature=key
	saved_source=c.eye
	advice=""
	why=""
	transfer.clear()
	final_walk.clear()
	itinerary.clear()
	cue=""
	metres=0.
	if pending.is_finite() and pending==b: b=connection(c,manager,b)
	if not b.is_finite() or c.aboard or (absf(c.altitude)>1.2 and not c.bounded):
		c.route.clear()
		c.source=c.eye
		c.last_goal=Vector2.INF
		if c.aboard: why="В пути"
		elif b.is_finite(): why="Выйдите на улицу"
	elif not G.LIMIT[city].has_point(b):
		c.route.clear()
		why="За пределами города"
	elif city==3 or c.bounded or c.eye.distance_to(b)<178.:
		local(c,b)
	else:
		intercity(c,city,b,closures)
	if not c.route.is_empty():
		for box:Rect2 in closures:
			if box.has_point(b):
				c.route.clear()
				why="Проход закрыт"
				break
	if c.route.size()>0:
		itinerary.append(["walk",c.route[0],c.route[-1]])
		if transfer.size()>1:
			var exit:=transfer[-1]
			if method==1: exit.x-=3.4
			for n in range(1,transfer.size()):
				itinerary.append(["express" if method==1 else "ferry",transfer[n-1],transfer[n]])
			var last:=Radar.new()
			last.eye=exit
			last.target=c.target
			last.pin=c.target
			if exit.distance_to(c.target)<90.:
				final_walk=approach(city,exit,c.target,closures)
			else:
				last.blocks.append_array(closures)
				intercity(last,city,c.target,closures)
				final_walk=last.route
			if final_walk.is_empty():
				advice="Проверьте выход"
			else:
				itinerary.append(["walk",exit,c.target])
		elif advice!="": itinerary.append([advice,b])
		var info:=directions(c.route)
		metres=info[0]
		cue=info[1]
		if cue=="↑" and advice: cue=advice
		if final_walk.size():
			for line in [transfer,final_walk]:
				for j in range(1,line.size()): metres+=line[j-1].distance_to(line[j])
	elif why=="" and b.is_finite():
		transfer.clear()
		final_walk.clear()
		why="Проверьте мост и ярус" if city==3 else ("Вода или преграда" if city==2 else "Проход закрыт")
	if c.aboard: transfer.clear()
	route_changed.emit(c.route.duplicate(),itinerary.duplicate(true),why)

static func local(c,point:Vector2):
	var final:Vector2=c.target
	c.target=point
	c.path(.42)
	c.target=final

static func intercity(c,city:int,b:Vector2,barriers:=[]):
	var graph:=street(city)
	var removed:=[]
	for rect:Rect2 in barriers:
		for id in graph.get_point_ids():
			var a:=graph.get_point_position(id)
			if not rect.grow(104.).has_point(a): continue
			for edge in graph.get_point_connections(id):
				var p:=graph.get_point_position(edge)
				if Rect2(a,Vector2.ZERO).expand(p).grow(.51).intersects(rect):
					removed.append(Vector2i(id,edge))
					graph.disconnect_points(id,edge)
	var chain:=graph.get_point_path(graph.get_closest_point(c.eye),graph.get_closest_point(b))
	for link in removed: graph.connect_points(link.x,link.y)
	c.route.clear()
	if chain.is_empty(): return
	# Replace the first one or two sectors with the actual collision path.
	var index:=0
	while index+1<chain.size() and c.eye.distance_to(chain[index+1])<172: index+=1
	c.source=Vector2.INF
	local(c,chain[index])
	if c.route.is_empty(): return
	var tail:=approach(city,chain[-1],b,barriers)
	if tail.is_empty():
		c.route.clear()
		return
	for j in range(index+1,chain.size()): c.route.append(chain[j])
	c.route.append_array(tail)
	c.last_goal=b

# Keep manoeuvre text and distance independent of the display polyline LOD.
static func directions(path:PackedVector2Array) -> Array:
	var distance:=0.
	var hint:=""
	var incoming:=Vector2.ZERO
	for i in range(1,path.size()):
		var segment:=path[i]-path[i-1]
		if segment.length_squared()<.0025: continue
		if incoming!=Vector2.ZERO and hint=="" and distance>=2.:
			var turn:=incoming.angle_to(segment)
			if absf(turn)>.69:
				hint=("↱ " if turn>0 else "↰ ")+"%d м"%roundi(distance)
		distance+=segment.length()
		incoming=segment
	if hint=="": hint="На месте" if distance<3. else "↑"
	return [distance,hint]
