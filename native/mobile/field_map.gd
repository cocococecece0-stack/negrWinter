extends "radar.gd"
const Fixture = preload("res://native/interior_world/fixture.gd")
## Static-body footprints are sampled only when a neighbourhood, deck or
## reversible world revision changes. No viewport, ray fan or navmesh bake.
var decks: Array[Rect2] = []
var locks: Array[Vector2] = []
var region := -1
var altitude := 0.
var envelope := Rect2()
var pin_key := ""
var borders: Array[Vector2] = []
var chapter := ""
var goal_name := ""
var cover: String
var door: String
var can_rewind := false
var can_break := false
var aboard := false
var status := ""
var goal3 := Vector3.INF
var dirty := true
var bounded := false
var tick := 0
var serial := ""
const Address=preload("../interface/address.gd")
var pin_origin:=""
var world_route:=false
var overland:=preload("../interface/guidance.gd").new()
var gps := preload("../interface/navigation.gd").new()
# One waypoint per district and level, stored beside existing journey data.
func place_pin(scene,value: Vector2):
	pin=value
	if pin!=gps.pending: gps.select(pin,roundi(altitude),0)
	source=Vector2.INF
	if pin.is_finite():
		if pin_origin!="" and pin_origin!=pin_key: scene.world.progress.erase(pin_origin)
		pin_origin=pin_key
		scene.world.progress[pin_key]=[pin.x,pin.y]
	elif not scene.world.progress.erase(pin_origin if pin_origin else pin_key):
		return
	if scene.world.save_world():
		Address.remember(scene.save_slot,pin_origin,pin,gps.floor_y,gps.method)

func read_pin(scene):
	pin_origin=pin_key
	pin = Vector2.INF
	var coords = scene.world.progress.get(pin_key)
	if coords is Array and coords.size()==2:
		for n in coords:
			if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or absf(n)>24000.: return
		pin=Vector2(coords[0],coords[1])

func draw(c: CanvasItem,p: Vector2,r: float,center: Vector2,range_m: float):
	# The base radar paints its own colour and an off-screen target even
	# when locked. Give it just the visible legs, then overlay one chevron.
	var full:=route
	var goal:=target
	if full.size()>44: route=full.slice(0,44)
	if not route.is_empty() and gps.advice!="" and gps.floor_y!=roundi(altitude) and bounded:
		target=full[-1]
	super.draw(c,p,r,center,range_m)
	route=full
	target=goal
	if heading_up: c.draw_set_transform(p-p.rotated(-bearing),-bearing)
	var k:=r/range_m
	var accent:=preload("../interface/options.gd").accent()
	var shown:=false
	for i in range(1,mini(route.size(),44)):
		var a:Vector2=(route[i-1]-center)*k
		var b:Vector2=(route[i]-center)*k
		var dir:=(b-a).normalized()
		if a.length()<14.: a+=dir*minf(14.,a.distance_to(b))
		segment(c,p,r-4.,a,b,accent,2.3)
		var at:=(a+b)*.5
		if not shown and at.length()>25. and at.length()<r-17. and a.distance_to(b)>14.:
			var edge:=dir.orthogonal()*5.
			c.draw_polyline(PackedVector2Array([p+at+edge-dir*4.,p+at+dir*3.,p+at-edge-dir*4.]),accent,2.4,true)
			shown=true
	if route.is_empty() and target.is_finite() and gps.why and not aboard:
		var blocked:=p+((target-center)*k).limit_length(r-13)
		c.draw_circle(blocked,12.,Glass.INK,true,-1,true)
		Glass.icon(c,"close",blocked,20,Color("ff9777"))
	for i in range(0,borders.size(),2):
		segment(c,p,r-2.,(borders[i]-center)*r/range_m,(borders[i+1]-center)*r/range_m,Color("dfc58598"),1.5)
	for point in locks:
		var d := (point-center)*r/range_m
		if d.length()<r-10.: Glass.icon(c,"close",p+d,24,Color("ff9477"))

	if heading_up: c.draw_set_transform(Vector2.ZERO)

func watch(_id: String, _data: Dictionary):
	dirty = true

func sync(scene,book):
	var city = scene.districts
	var player = scene.player
	var xyz: Vector3 = player.global_position
	eye = flat(xyz)
	bearing = -player.rotation.y
	altitude = xyz.y-.9
	var current: int = city.district if city.active else -1
	var deck := roundi(altitude/3.)
	var slot := "waypoint/v1/%d/%d"%[current,int(altitude>25.)]
	if current!=region or slot!=pin_key:
		var carry := gps.pending.is_finite() and pin==gps.pending and gps.G.family(current)==gps.G.family(region)
		region = current
		pin_key = slot
		if not carry:
			read_pin(scene)
			var hint:=Address.restore(scene.save_slot,pin_key,pin,altitude)
			gps.select(pin,hint.x,hint.y)
		dirty = true
	var night = city.night_city
	var key := str([city.center,deck,night.progress if night else -1,night.streets.bits if night else -1,scene.world.next_event_id])
	if dirty or serial!=key or last_build.distance_to(eye)>52.:
		serial = key
		dirty = false
		layer = -2
		last_build = eye
		source = Vector2.INF
		_rebuild(scene)
		blocks.append_array(gps.closures)
		for item in gps.G.poi(gps.G.family(current)):
			if eye.distance_to(item[1])>170 or absf(item[3]-altitude)>4.: continue
			if item[2] not in ["district","signal"]: marks[item[0]]=item[1]
	goal3 = Vector3.INF
	chapter = "Морозов"
	status = city.status() if city.active else scene.mission.objective
	goal_name = status.split("\n")[-1]
	aboard = false
	if not city.active:
		goal_name = scene.mission.objective.get_slice(" / ",1)
		goal3 = [Vector3(0,1,-7),Vector3(-5,1,12),Vector3(0,1,0),Vector3(0,1,19)][scene.mission.stage]
	elif night:
		chapter = night.TITLES[night.court]+" · %d м"%roundi(altitude)
		aboard = night.tower and night.tower.riding
		if city.pin.visible: goal3 = city.pin.global_position
		if altitude>25 and night.tower:
			for i in 3:
				if (night.tower.bits&(1<<i))==0:
					goal3 = night.tower.to_global(night.tower.LOCATIONS[i])
					goal_name = night.tower.NAMES[i]
					break
	elif city.xinhai:
		chapter = "Синьхай"
		aboard = city.canal.riding
		if city.canal.step<3:
			goal3 = city.canal.target()
			goal_name = city.canal.STATIONS[city.canal.step]
		elif city.line.grid!=7:
			var station := -300. if city.line.grid&1==0 else (300. if city.line.grid&2==0 else 32.)
			if absf(eye.y-station)<90:
				goal3 = Vector3(12008 if station==32. else 11980,1,station)
				goal_name = "Подстанция"
			else:
				var current_stop := 32. if absf(eye.y)<170 else signf(eye.y)*300.
				goal3 = Vector3(12004.6 if station<0. else 12011.4,1,current_stop)
				goal_name = "Экспресс · "+("Канал" if current_stop!=32. else ("Сады" if station<0 else "Верфь"))
	elif city.aurelia:
		var a = city.chapter
		aboard = a.direction!=0
		chapter = a.NAMES[a.zone(xyz-a.HUB)]
		if a.stage!=3 or altitude>30: goal3 = a.HUB+a.goal()
	else:
		chapter = city.NAMES[current]
		if not city.signals&(1<<current):
			goal3 = city.relay(current)
			goal_name = "Запись Лики"
	if book!=null and book.has_method("track"): book.track(self)
	target = pin if pin.is_finite() else flat(goal3)
	if pin.is_finite() and goal_name.is_empty(): goal_name = "Моя отметка"
	if city.country.rail.riding:
		aboard=true
		var train=city.country.rail
		chapter=train.G.LANDMARKS[train.index]
		status="Поезд\n"+("Морозов" if train.reverse else "Синьхай")+" · %d с · "%ceili((train.duration-train.elapsed)/(3. if train.fast else 1.))+train.nameplate()
	span = 98. if aboard else (52. if night else 74.)
	overland.read_destination(city)
	var guide:bool=city.active and not aboard and (overland.destination.is_finite() or pin.is_finite() and (gps.method==4 or city.country.driving()))
	if world_route!=guide:
		world_route=guide
		gps.signature.clear()
		source=Vector2.INF
	if not city.country.outside and not guide:
		gps.update(self,city)
	overland.guide(self,city)
	update_actions(scene)
	tick+=1

func update_actions(scene):
	cover=""
	var p = scene.player
	var city = scene.districts
	door = ""
	can_break = false
	can_rewind = false
	if city.country.rail.near or city.country.rail.riding:
		door=city.country.rail.nameplate()
		return
	if city.country.driving():
		if absf(city.country.tour.car.velocity)<.35: door="Выйти из GT"
		return
	if city.country.sites.selected>=0:
		door=city.country.sites.action()
		return
	if city.country.at_radio():
		door="Ответить по рации"
		return
	if city.country.near_car():
		door="Сесть в Pacific GT"
		return
	if aboard:
		if city.aurelia and city.chapter.direction==city.chapter.exchange.RIDING and city.chapter.clock<city.chapter.exchange.arrival and city.chapter.clock-city.chapter.exchange.began>1.8 and city.chapter.exchange.release<0.:
			door = "Отменить поездку"
		return
	if p.life and p.life.grip.held:
		door = "Вернуть на место"
		can_rewind = true
		return
	var inside = p.interior_world
	if inside and inside.active and inside.inside:
		var residence:Dictionary=inside.residence_action() if inside.has_method("residence_action") else {}
		if not residence.is_empty():
			door=residence.label
			can_rewind=_history(scene.world,residence.history)
			return
		var i: int = inside.active.aim(p)
		if i>=0:
			door = inside.active.prompt(i)
			if inside.active is Fixture and i<inside.active.ACTIONS.size():
				can_rewind = _history(scene.world,inside.active.key+inside.active.ACTIONS[i])
			if i==5 and inside.active.stock: can_rewind = _history(scene.world,inside.active.stock.id)
			if inside.active.has_method("_id"): can_rewind = _history(scene.world,inside.active._id(inside.active.landing))
			return
	if city.active:
		for key in ["Действие · ","E · "]:
			if key in status:
				door = status.split(key)[-1].get_slice(" / ",0)
				can_rewind = "Отмотать" in status
				return
	var id: String = p.aimed_id()
	var core=scene.get_node_or_null("CausalWorld")
	if core and core.has_zone(id):
		var order:Dictionary=core.get_projection("dispatch",id)
		door="Осмотреть след"
		if order: door="Осмотр · %s · %d с"%[core.Pulse.LABELS[order.team],order.seconds]
		can_break=core.get_projection("impact",id).get("value",0)<3
		can_rewind=not core.last_hit(id).is_empty()
		return
	can_break = scene.structure.nodes.has(id)
	if scene.interiors.devices.has(id):
		var info = scene.interiors.devices[id]
		var active: bool = scene.world.states[id].get("active",false)
		match info.kind:
			"door": door = "Закрыть дверь" if active else "Открыть дверь"
			"light": door = "Погасить свет" if active else "Включить свет"
			_:
				door = "Выключить питание" if active else "Включить питание"
				cover = "Закрыть щит" if scene.interiors.cover_open else "Открыть щит"
	can_rewind = _history(scene.world,p.rewind_target())
	if id.is_empty() and not can_rewind and p.life:
		door = p.life.prompt
		can_rewind = p.life.reversible

static func _history(world,id: String) -> bool:
	if id.is_empty(): return false
	for ev in world.events:
		if ev.object_id==id: return true
	return false

func _rebuild(scene):
	blocks.clear()
	lanes.clear()
	marks.clear()
	locks.clear()
	decks.clear()
	borders.clear()
	var city = scene.districts
	bounded = city.night_city!=null or city.aurelia and altitude>30.
	channel = city.xinhai
	if city.night_city:
		var n = city.night_city
		for body in n.find_children("*","StaticBody3D",true,false): _shapes(body)
		for i in 3:
			var c := Vector2(16000+100*i,0)
			if altitude<3.:
				lanes.append_array([c,c+Vector2(0,44),c+Vector2(9,40),c+Vector2(9,70),c+Vector2(9,70),c+Vector2(0,70),c+Vector2(0,70),c+Vector2(0,88)])
				marks[n.streets.ROOMS[i]]=c+Vector2(0,88)
				if n.bridges[i].collision_layer: lanes.append_array([c,c+Vector2(0,-31)])
				else: locks.append(c+Vector2(0,-8))
				if i<2:
					if n.streets.bridges[i].collision_layer: lanes.append_array([c+Vector2(0,70),c+Vector2(100,70)])
					else: locks.append(c+Vector2(50,70))
		if n.tower:
			var base := flat(n.tower.global_position)
			marks["Подъёмник"] = base
			if altitude>25.:
				for i in 3:
					var stop := base+flat(n.tower.LOCATIONS[i])
					marks[n.tower.NAMES[i]]=stop
					lanes.append_array([base,stop])
		return
	# Intersect the 5 x 5 streamed cells with the same clamps used by the player.
	envelope = Rect2(Vector2(city.center)*100.-Vector2(249,249),Vector2(498,498))
	if channel:
		envelope = envelope.intersection(Rect2(11751,-349,498,698))
	elif city.aurelia:
		envelope = envelope.intersection(Rect2(7001,-999,1998,1998))
		borders.append_array([Vector2(8200,-999),Vector2(8200,999),Vector2(7001,200),Vector2(8999,200)])
	else:
		envelope = envelope.intersection(Rect2(-2999,-1999,7998,7998))
		for x in [-1000,1000,3000]: borders.append_array([Vector2(x,-1999),Vector2(x,5999)])
		borders.append_array([Vector2(-2999,2000),Vector2(4999,2000)])
	for tile in city.tiles.values():
		var center := flat(tile.global_position)
		_shapes(tile)
		for body in tile.find_children("*","StaticBody3D",true,false): _shapes(body)
		if channel and absf(center.y)<1.:
			for sign_z in [-1,1]:
				var side := center+Vector2(0,sign_z*17)
				lanes.append_array([side-Vector2(50,0),side+Vector2(50,0)])
			lanes.append_array([center-Vector2(0,50),center+Vector2(0,50)])
			for side in [-1,1]:
				blocks.append(Rect2(center+Vector2(-50 if side<0 else 4,-10),Vector2(46,20)))
		elif not bounded:
			lanes.append_array([center-Vector2(0,50),center+Vector2(0,50),center-Vector2(50,0),center+Vector2(50,0)])
	if channel:
		for i in 3: marks[city.line.TITLES[i]] = Vector2(12008,city.line.STOPS[i])
		for i in 4: marks["Причал "+str(i+1)] = Vector2(11900+100*i,0)
	elif city.aurelia:
		for body in city.chapter.find_children("*","StaticBody3D",true,false): _shapes(body)
		marks["Монорельс"]=flat(city.chapter.HUB+city.chapter.exchange.ENTRY)
		marks["Лифт"]=flat(city.chapter.HUB+city.chapter.LIFT)
		if bounded: marks["Архив"]=flat(city.chapter.HUB+city.chapter.ARCHIVE)
	else:
		for i in 8:
			if city.signals&(1<<i): marks[city.NAMES[i]]=flat(city.relay(i))
		if eye.length()<250.:
			for parent in [scene.structure,scene.interiors,scene.get_node("Stairwell"),scene.get_node("Entrance")]:
				for body in parent.find_children("*","StaticBody3D",true,false): _shapes(body)
			for id in scene.interiors.devices:
				var dev = scene.interiors.devices[id]
				if dev.kind=="door": marks[id]=flat(dev.node.global_position)
	var inside = scene.player.interior_world
	if inside and inside.active:
		for body in inside.active.find_children("*","StaticBody3D",true,false): _shapes(body)

func _shapes(body: StaticBody3D):
	if not (body.collision_layer&1): return
	var level_y := altitude if bounded else 0.
	for owner in body.get_shape_owners():
		if body.is_shape_owner_disabled(owner): continue
		var frame: Transform3D = body.global_transform*body.shape_owner_get_transform(owner)
		if flat(frame.origin).distance_squared_to(eye)>90000: continue
		for i in body.shape_owner_get_shape_count(owner):
			var shape = body.shape_owner_get_shape(owner,i)
			if not shape is BoxShape3D: continue
			var aabb: AABB = frame*AABB(-shape.size*.5,shape.size)
			if bounded and absf(aabb.end.y-level_y)<.31:
				decks.append(Rect2(flat(aabb.position),flat(aabb.size)))
			elif aabb.end.y>level_y+.23 and aabb.position.y<level_y+1.74:
				block(aabb)

func prepare_grid(grid: AStarGrid2D,origin: Vector2,spacing: float):
	grid.fill_solid_region(grid.region,true)
	var traversable: Array = decks if bounded else [envelope]
	for rect: Rect2 in traversable:
		var first := Vector2i(((rect.position-origin)/spacing).ceil())
		var last := Vector2i(((rect.end-origin)/spacing).floor())+Vector2i.ONE
		var zone := Rect2i(first,last-first).intersection(grid.region)
		if zone.has_area(): grid.fill_solid_region(zone,false)
