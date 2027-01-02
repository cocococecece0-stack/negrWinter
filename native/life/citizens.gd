extends RefCounted
## Route owners still own motion and collisions. This adapter can ask for a
## pause and an upper-body gesture. It cannot move a vehicle or a mission NPC.
signal reaction(id: String, reason: StringName)
signal passenger_changed(route: String, aboard: bool)
signal encounter(id: String, outcome: StringName)
const Residents = preload("res://native/living/residents.gd")
const Walker = preload("res://native/aurelia_walker.gd")
const Venue = preload("res://native/aurelia.gd")
const Moments = preload("street_moments.gd")
const PREFIX := "meeting_v1/"
const NORTH := [
	["Показать место под крышей","Спасибо. Здесь хоть снег за ворот не летит."],
	["Подтвердить остановку у вокзала","Успею к отправлению. Я уже хотел идти пешком."],
	["Уточнить, где ждут смену","Точно, вон остальные следы у павильона."],
	["Подсказать укрытие от ветра","Здесь с реки дует прямо в лицо. Постою за стеклом."],
	["Указать остановку Академгородка","Вот и табличка. Без очков издалека не разглядеть."],
	["Показать название на табличке","Телецентр, верно. Я здесь впервые."],
	["Подсказать место сбора у ТЭЦ","Спасибо. Подожду напарника здесь."],
	["Подтвердить остановку у аэродрома","Снегом замело указатель. Теперь вижу."]
]
const OFFERS := {
	"commuter":["Показать пассажиру остановку","Спасибо. Подожду под крышей.",&"hail"],
	"neighbor":["Предупредить о наледи","Пойду вдоль домов, там посыпали.",&"survey"],
	"visitor":["Указать вход с площади","Вижу двери. Спасибо!",&"demur"],
	"tea":["Предложить место у чайного стола","Отсюда так хорошо видно сад.",&"survey"],
	"vendor":["Сверить номер причала","Причал верный. Можно готовить груз.",&"adjust"],
	"reader":["Указать на переплёт","Уцелело даже тиснение на корешке.",&"survey"],
	"artisan":["Предупредить о сбое хода","Послушайте, теперь удары ровные.",&"adjust"],
	"rain":["Предупредить о ливне","Пережду под навесом.",&"hail"]
}
var life
var crowd: Residents
var sites := {}
var live := {}
var leases := {}
var startled := {}
var quiet := {}
var route := ""
var port
var vendor
var now := 0.
var focus := ""
var key := ""

func setup(owner):
	life = owner
	var city = owner.scene.districts
	for n in city.get_children():
		if n is Residents: crowd = n
	for zone in 8:
		for i in 2:
			var stop: Vector3 = city.STOPS[zone]
			var commuter: bool = i==int(stop.x>0.)
			var x := 9.45 if i else -9.45
			var origin: Vector3 = city.point(zone)+Vector3(x,-.088,0.)
			_site("north/%d/%d"%[zone,i],"commuter" if commuter else "neighbor",
				origin+Vector3.BACK*(13.2 if commuter else -13.2),origin+Vector3.BACK*(stop.z+1.28 if commuter else -38.8))
	for i in 4:
		var o: Vector3 = Venue.HUB+Venue.PLAZAS[i]+Vector3(-29.,-.085,29.)
		_site("plaza/%d"%i,"visitor",o+Vector3(17.,0,-18.5),o+Vector3(-1.85,0,.5))
		var dock := Vector3(11934.+i*100.,-.08,36.12 if i%2 else -36.12)
		_site("dock/%d"%i,"vendor",dock,dock)
	_site("garden","tea",Vector3(11978.72,-.09,-295.29),Vector3(11981.28,-.09,-295.29))
	for i in 3:
		var market := Vector3(16000.+i*100.+(-16.39 if i==1 else 16.39),-.09,78.+i*8.)
		_site("court/%d"%i,"artisan" if i==1 else "reader",market-Vector3.BACK*1.28,market+Vector3.BACK*1.28)
	owner.pool.struck.connect(_noise)
	owner.scene.world.after_rewind.connect(_undo)
	owner.scene.world.slot_loaded.connect(clear)

func _site(id: String, role: String, home: Vector3, work: Vector3):
	sites[id] = {"role":role,"home":home,"work":work,"shift":posmod(id.hash(),72)}

func _release_walk(w):
	if not is_instance_valid(crowd): return
	if w==crowd.patrons.actor: crowd.patrons.request_end(0.)
	elif w.get_parent()==crowd: crowd.request_end(w.get_index(),INF)

func clear():
	for id in live:
		var w = live[id]
		if is_instance_valid(w):
			_release_walk(w)
			w.life_action = &""
			w.life_pause = false
	live.clear()
	leases.clear()
	quiet.clear()
	startled.clear()
	focus = ""
	port = null
	vendor = null

func _undo(kind: StringName, ids: Array):
	if kind!=&"object":
		clear()
		return
	for id in ids:
		if id.begins_with(PREFIX):
			var who: String = id.trim_prefix(PREFIX)
			quiet.erase(who)
			encounter.emit(who,&"reversed")
			if live.has(who) and is_instance_valid(live[who]): _direct(who,live[who])

func _memory(id: String) -> Dictionary:
	return life.scene.world.states.get(PREFIX+id,{})

func _recent(id: String, seconds: float) -> bool:
	var time = _memory(id).get("time")
	return (time is float or time is int) and now>=time and now-time<seconds

# Projection only. It is never used to teleport a walker through a wall.
func describe(id: String) -> Dictionary:
	if not sites.has(id): return {}
	var site: Dictionary = sites[id]
	var t := fposmod(now+site.shift,72.)
	var plan: StringName = &"outbound" if t<24. else (&"dwell" if t<42. else (&"return" if t<66. else &"rest"))
	var fraction := clampf(minf(t/24.,(66.-t)/24.),0.,1.)
	var position: Vector3 = site.home.lerp(site.work,fraction)
	if site.role=="visitor":
		var path = preload("res://native/aurelia_visit.gd").new()
		var at: Vector2 = path.point(5.*fraction if t<42. else 10.-5.*fraction)
		position = site.home+Vector3(at.x-17.,0.,at.y+18.5)
	if site.role=="vendor": plan = &"rest" if plan==&"rest" else &"work"
	var actor = live.get(id)
	if is_instance_valid(actor): position = actor.global_position
	if _recent(id,5.): plan = &"answer"
	if startled.get(id,0.)>now: plan = &"listen"
	if leases.has(id): plan = &"scene"
	return {"id":id,"position":position,"role":site.role,"home":site.home,"work":site.work,
		"intent":plan,"memory":_memory(id).duplicate(true),"active":is_instance_valid(actor)}

func request(id: String, owner: StringName, action: StringName, duration: float) -> bool:
	if owner==&"" or not is_instance_valid(live.get(id)) or not is_finite(duration) or duration<=0.: return false
	if action not in [&"hail",&"survey",&"demur",&"adjust",&"wait"]: return false
	if leases.has(id) and leases[id].owner!=owner: return false
	leases[id] = {"owner":owner,"until":now+minf(30.,duration),"action":action}
	_direct(id,live[id])
	return true

func release(id: String, owner: StringName) -> bool:
	if not leases.has(id) or leases[id].owner!=owner: return false
	leases.erase(id)
	if is_instance_valid(live.get(id)): _direct(id,live[id])
	return true

func _noise(_kind: String, at: Vector3, energy: float):
	if energy<.32: return
	for id in live:
		var w = live[id]
		if not is_instance_valid(w) or w.global_position.distance_squared_to(at)>42. or quiet.get(id,0.)>now: continue
		quiet[id] = now+6.
		startled[id] = now+1.65
		reaction.emit(id,&"impact")

func _direct(id: String, w):
	var action: StringName = &""
	var pause := false
	var site: Dictionary = sites[id]
	var visiting := fposmod(now+site.shift,72.)
	if visiting>=24. and visiting<42. and w.global_position.distance_squared_to(site.work)<1.:
		action = &"adjust" if site.role=="vendor" else &"survey"
		pause = site.role!="commuter"
	if site.role=="commuter" and life.climate.snowfall>.84 and w.global_position.distance_squared_to(site.work)<.65:
		action = &"hail"
		pause = true
	var memory:=_memory(id)
	var kind:=Moments.current(memory,now)
	if not kind.is_empty() and not leases.has(id):
		var dest:=Moments.target(site,memory)
		var arrived:=Moments.there(w.global_position,dest)
		var wait:bool=w.global_position.distance_squared_to(life.player.global_position)>7.*7.
		pause=arrived or wait
		action=Moments.LINES[kind][4] if arrived else (&"hail" if wait else &"")
		if site.role=="commuter":
			crowd.request_end(w.get_index(),dest.z)
		elif w==crowd.patrons.actor:
			crowd.patrons.request_end(1. if memory.to_work else -1.)
	else:
		_release_walk(w)
	if _recent(id,5.):
		action = Moments.LINES[kind][4] if kind and memory.get("shared",false) else OFFERS.get(memory.get("offer"),OFFERS[site.role])[2]
		pause = true
	if startled.get(id,0.)>now:
		action = &"demur"
		pause = true
	if leases.has(id):
		action = leases[id].action
		pause = true
	w.life_action = action
	w.life_pause = pause
	if site.role=="visitor" and pause:
		var flow = life.scene.districts.chapter.flow
		var s: Vector4 = flow.state[11]
		if not w.acting.reversing and not flow.visit.needs_door(s.x):
			s.w = maxf(s.w,.26)
			flow.state[11] = s

func _accept(id: String, w, next: Dictionary):
	if not is_instance_valid(w) or not w.is_visible_in_tree(): return
	if w.global_position.distance_squared_to(life.player.global_position)>28.*28.: return
	next[id] = w
	_direct(id,w)

func tick():
	now = life.climate.clock.seconds
	if is_instance_valid(crowd):
		# Same hour as Climate. City-specific pace and dwell, never a second clock.
		var hour:float=life.climate.forecast.hour(now)
		crowd.quiet_hours = hour<5.8 or hour>=18.45
		crowd.patrons.evening = crowd.quiet_hours
	var city = life.scene.districts
	var ticket: Dictionary = city.journey.ticket if city.journey else {}
	var line: String = ticket.get("route","")
	if route!=line:
		if not route.is_empty(): passenger_changed.emit(route,false)
		route = line
		if not route.is_empty(): passenger_changed.emit(route,true)
	for id in leases.keys():
		if leases[id].until<=now: leases.erase(id)
	var next := {}
	if city.aurelia:
		_accept("plaza/%d"%city.chapter.flow.visit.district,city.chapter.walkers.get(11),next)
	elif city.xinhai or city.night_city:
		if crowd and is_instance_valid(crowd.patrons.actor):
			var location := crowd.patrons.location
			if city.xinhai and location==3: _accept("garden",crowd.patrons.actor,next)
			elif city.night_city and location in [0,1,2]: _accept("court/%d"%location,crowd.patrons.actor,next)
		if city.xinhai:
			var hall = city.canal.port(city)
			if hall and (not is_instance_valid(port) or hall!=port):
				port = hall
				vendor = null
				for child in hall.get_children():
					if child is Walker and child.busy:
						vendor = child
						break
			if hall: _accept("dock/%d"%hall.index,vendor,next)
	elif crowd and crowd.district==city.district and crowd.get_child_count()==2:
		for i in 2: _accept("north/%d/%d"%[city.district,i],crowd.get_child(i),next)
	for id in live:
		if next.has(id): continue
		leases.erase(id)
		if is_instance_valid(live[id]) and not next.values().has(live[id]):
			_release_walk(live[id])
			live[id].life_pause = false
			live[id].life_action = &""
	live = next

# A deliberate second USE after following to the actual end, never a double tap.
func _arrival()->String:
	var memory:=_memory(focus)
	var kind:=Moments.current(memory,now)
	if kind.is_empty() or memory.get("shared",false) or _recent(focus,5.): return ""
	if not Moments.there(live[focus].global_position,Moments.target(sites[focus],memory)): return ""
	return kind

func select() -> String:
	focus = ""
	if life.district!=life.scene.districts.district: return ""
	var ray = life.player.ray
	var range_m := 2.85
	if ray.is_colliding(): range_m = minf(range_m,ray.global_position.distance_to(ray.get_collision_point())+.08)
	for id in live:
		var w = live[id]
		if leases.has(id) or not is_instance_valid(w) or not w.is_visible_in_tree(): continue
		var d: Vector3 = w.global_position+Vector3.UP*1.34-ray.global_position
		var along: float = -ray.global_basis.z.dot(d)
		if along<.2 or along>=range_m or (d+ray.global_basis.z*along).length_squared()>.245: continue
		focus = id
		range_m = along
	if focus.is_empty(): return ""
	key = sites[focus].role
	if _recent(focus,95.):
		var neighbor=life.scene.get_node_or_null("CausalWorld/Neighborhood")
		var arrival:=_arrival()
		if arrival: return Moments.LINES[arrival][2]
		var text:String=neighbor.title(focus) if neighbor else ""
		return text if text else "Вспомнить ответ"
	if life.climate.rainfall>.6 and key in ["visitor","vendor","tea"]: key = "rain"
	if key=="neighbor" and life.climate.state.ice<.06: return ""
	var kind:=Moments.offer(sites[focus],live[focus],life)
	if kind: return Moments.LINES[kind][0]
	if key=="commuter": return NORTH[life.scene.districts.district][0]
	return OFFERS[key][0]

func _reply(offer: String) -> String:
	if offer=="commuter": return NORTH[life.scene.districts.district][1]
	return OFFERS.get(offer,OFFERS[key])[1]

func use(rewind: bool) -> bool:
	if select().is_empty(): return false
	var world = life.scene.world
	var id := PREFIX+focus
	if rewind:
		if not world.rewind_object(id): life.notify("Встреча ещё не состоялась")
		return true
	if _recent(focus,95.):
		var neighbor=life.scene.get_node_or_null("CausalWorld/Neighborhood")
		var arrival:=_arrival()
		if arrival:
			var finished:=_memory(focus).duplicate(true)
			finished.shared=true
			finished.time=now
			if world.set_object_state(id,finished):
				_direct(focus,live[focus])
				life.notify(Moments.LINES[arrival][3],5.)
				encounter.emit(focus,&"shared")
			return true
		var line:String=neighbor.use(focus) if neighbor else ""
		if line:
			life.notify(line,5.)
			return true
		var memory:=_memory(focus)
		var recent:=Moments.current(memory,now)
		if recent: life.notify(Moments.LINES[recent][3 if memory.get("shared",false) else 1],3.)
		else: life.notify(_reply(memory.get("offer",key)),3.)
		return true
	if not world.states.has(id):
		world.register_object(id,null,1.)
		world.objects.erase(id)
	var record:={"offer":key,"time":now,"count":int(_memory(focus).get("count",0))+1}
	var kind:=Moments.offer(sites[focus],live[focus],life)
	Moments.begin(record,kind,sites[focus],live[focus])
	if not world.set_object_state(id,record): return false
	_direct(focus,live[focus])
	life.notify(Moments.LINES[kind][1] if kind else _reply(key),3.)
	encounter.emit(focus,&"answered")
	return true
