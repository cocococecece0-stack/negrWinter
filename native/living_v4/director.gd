extends Node
const Life=preload("life.gd")
const Album=preload("res://native/interface/phone/album.gd")
const Homes=preload("res://native/world/wave4/anchors.gd")
signal phone_cue(actor_id:String,event_id:String,cue:String,region_id:String)
var session_call:={}
var chime:AudioStreamPlayer
var gestures:={}
var last_generation:=-1
const G=preload("res://native/country/geo.gd")
var life:=Life.new()
var core
var host
var sites:={}
var kitchen
var next:=-1
var generation:=-1
var serial:=0
var last_tea:=-10000
func install(c)->bool:
	if not c or c.ABI!="nw.causal/4.1" or c.has_node("Neighborhood"): return false
	name="Neighborhood"
	core=c
	host=c.host
	life.core=c
	core.add_child(self)
	core.world.timeline_loaded.connect(_hang_up)
	core.rewind_started.connect(_on_rewind)
	add_to_group("wave4_ui")
	for w in Life.Book.PEOPLE:
		var p:Array=Life.Book.PEOPLE[w]
		if p[2]!="radio": sites[p[2]]=w
		elif w=="nikita": sites[p[3][1]]=w
	return true
func ui_abi()->String: return "nw.ui/1"
func _weather()->Dictionary:
	var out:={"chrono":not core.db.archive.is_empty()}
	for r in Life.Pop.REGIONS: out[r]=core.get_projection("regional",r).get("fronts",0)>0
	if not core.atlas:
		var air=host.get_node("Climate")
		if air.gust>.84 or air.rainfall>.75 or air.snowfall>.75: out[core.current_region()]=true
	return out
func distances()->Dictionary:
	var out:={}
	var region:String=core.current_region()
	for w in Life.Book.PEOPLE:
		var p:Array=Life.Book.PEOPLE[w]
		if p[1]!=region: continue
		if p[2]=="radio":
			var zone:Dictionary=core.network.zones.get(p[3][1],{})
			if not zone.is_empty() and zone.region==region:
				var pt:Vector3=zone.point
				if zone.chart==-1: pt-=G.SHIFT[host.districts.country.frame]
				out[w]=core.eye().distance_to(pt)
		elif not core.atlas and host.player.life:
			var actor=host.player.life.citizens.live.get(p[2])
			if is_instance_valid(actor) and actor.is_visible_in_tree(): out[w]=core.eye().distance_to(actor.global_position)
	return out
func _on_rewind(_id:String):
	_hang_up()
	next=-1
	gestures.clear()

func _hang_up():
	session_call={}
	if is_instance_valid(chime): chime.stop()

func _online()->bool:
	if core.atlas or core.current_region()!="CORRIDORS": return true
	var gorge:Dictionary=core.network.zones.get("corridors.axis.01",{})
	if not gorge: return true
	return core.eye().distance_to(gorge.point-G.SHIFT[host.districts.country.frame])>45.

func context()->Dictionary:
	var near:=[]
	var dist:=distances()
	for w in dist:
		if dist[w]<=(6. if Life.Book.PEOPLE[w][2]=="radio" else 3.1): near.append(w)
	var region:String=core.current_region()
	var home:=false
	var zone:=""
	var online:=_online()
	if not core.atlas:
		var room=host.player.interior_world
		home=is_instance_valid(room) and room.inside and is_instance_valid(room.active) and room.zone in Homes.HOUSES
		if home: zone=Homes.HOUSES[room.zone]
	var photo:={}
	var album:=Album.new(core.world.save_slot)
	if album.files.size():
		photo=album.metadata(album.files[0])
		photo.ref=album.files[0].get_basename().sha256_text().left(20)
	var poi:=""
	var best:=15.
	for id in core.network.regions.get(region,[]):
		var site:Dictionary=core.network.zones[id]
		var point:Vector3=site.point
		if site.chart==-1: point-=G.SHIFT[host.districts.country.frame]
		var distance:float=point.distance_to(core.eye())
		if distance<best:
			poi=id
			best=distance
	var venue:String=core.network.zones.get(poi,{}).get("venue","")
	var active_device:=false
	if region=="CORRIDORS":
		var selected:int=host.districts.country.sites.selected
		var field:String={0:"stove_v1",10:"lightwatch_v1",12:"echo_v1"}.get(selected,"")
		if field:
			poi="country.site."+str(selected)
			active_device=core.world.progress.get(field,false)==true
	var cat_ready:bool=home and host.player.life and host.player.life.encounters.notes.result("22") in ["dry","hatch"]
	return {"cat_ready":cat_ready,"rest":home and core.can_rest(),"slot":core.world.save_slot,"region_id":region,"near":near,"home":home,"zone":zone,
		"poi_id":poi,"venue":venue,"active_device":active_device,"photo":photo,"online":online,"weather":_weather(),"story":core.world.progress.get("return_ticket_v1",{})}
func _physics_process(_dt:float):
	if not core or not core.db: return
	var t:int=core.db.tick
	if core.db.generation==generation and t>=next-30 and t<next: return
	next=t+30
	generation=core.db.generation
	var weather:=_weather()
	life.pop.batch(t,generation,weather)
	var active:=distances()
	if not core.atlas and host.player.life:
		_street(active,weather,t)
	life.pop.tiers(active,t)
	if session_call: _play_call(t)
	if core.atlas: return
	var room=host.player.interior_world
	if not is_instance_valid(room) or not room.inside or room.zone not in Homes.HOUSES or not is_instance_valid(room.active):
		if is_instance_valid(kitchen):
			kitchen.free()
			kitchen=null
		return
	if is_instance_valid(kitchen) and kitchen.get_parent()!=room.active: kitchen.free()
	if not is_instance_valid(kitchen):
		kitchen=preload("kitchen.gd").new()
		kitchen.setup(room.active)
	kitchen.refresh(life,Homes.HOUSES[room.zone],host.player,t)
func ui_snapshot(scope:Dictionary)->Dictionary:
	var ctx:=context()
	if scope.get("slot")!=ctx.slot or scope.get("region_id")!=ctx.region_id: return {}
	var model:=life.snapshot(ctx)
	model.postgame=ctx.story.get("episode")=="free" and not core.atlas
	model.poi_id=ctx.poi_id
	model.online=ctx.online
	model.clock="%02d:%02d"%[posmod(12+core.db.tick/1800,24),core.db.tick%1800/30]
	model.weather="Непогода" if ctx.weather.get(ctx.region_id,false) else "Спокойно"
	return model
func ui_request(req:Dictionary)->Dictionary:
	if core.world.incompatible_slot or core.world.has_meta("ticket_read_only") or core.world.batch_depth>0:
		return {"status":"unavailable","request_id":req.get("request_id","")}
	var ctx:=context()
	var result:=life.request(req,ctx)
	if result.get("op")=="call" and not core.atlas:
		var event:Dictionary=core.db.by_id[result.event_id]
		session_call={"id":result.event_id,"actor":event.target_ref.get_slice(".",1),"tick":event.tick,
			"region":ctx.region_id,"gen":core.db.generation,"slot":ctx.slot,"part":-1,"topic":event.amount}
	return result
func _op(w:String)->String:
	if w=="": return ""
	if life.event(w,"meet").is_empty(): return "meet"
	if not life.event(w,"pause").is_empty(): return ""
	if not life.event(w,"visit").is_empty(): return "reply" if life.event(w,"reply").is_empty() else ""
	var inv:=life.event(w,"inv")
	if inv.get("amount",0)!=1: return "invite"
	if core.db.tick-inv.tick<22*60: return ""
	return "remote" if _weather().get(Life.Book.PEOPLE[w][1],false) else "visit"
func title(site:String)->String:
	var w:String=sites.get(site,"")
	var op:=_op(w)
	if not op: return ""
	return {"meet":"Познакомиться","invite":"Предложить встречу","visit":"Остаться поговорить","remote":"Созвониться вместо прогулки","reply":"Поблагодарить за разговор"}[op]+" · "+Life.Book.PEOPLE[w][0]
func use(site:String)->String:
	var w:String=sites.get(site,"")
	var op:=_op(w)
	if not op: return ""
	var ctx:=context()
	life.snapshot(ctx)
	for target in life.offers:
		var f:Dictionary=life.offers[target]
		if f.op!=op or f.actor!=w: continue
		serial+=1
		var req={"target_ref":target,"kind":f.verb,"timeline_id":str(core.db.generation),"region_id":ctx.region_id,"slot":ctx.slot,"request_id":"walk.%d.%d.%d"%[core.db.generation,core.db.seq+1,serial]}
		if ui_request(req).status=="accepted":
			life.pop.hold(w,core.db.tick)
			var p:Array=Life.Book.PEOPLE[w]
			return {"meet":p[7],"invite":"Договорились списаться после смены.","visit":p[10],"remote":p[9],"reply":Life.Book.postcard(w,core.db.tick/Life.Pop.DAY)}[op]
	return ""
func tea_hint()->String:
	if core.atlas or not is_instance_valid(kitchen) or not host.player.interior_world.inside or not kitchen.aimed(host.player.ray): return ""
	return "Взять кружку в ладони"
func tea_use()->String:
	if tea_hint().is_empty(): return ""
	var t:int=core.db.tick
	var text:="Пальцы уже оттаяли. У окна тихо шипит батарея." if t>=last_tea and t-last_tea<900 else "Фарфор прогрелся насквозь. Пар щекочет переносицу."
	last_tea=t
	return text

# Short gestures only on existing, in-range actors. Never assign their transform,
# overwrite a lease, force a vehicle stop or instantiate an extra pedestrian.
func _street(active:Dictionary,weather:Dictionary,t:int):
	var cast=host.player.life.citizens
	if generation!=last_generation:
		gestures.clear()
		last_generation=generation
	for site in cast.live:
		var actor=cast.live[site]
		if not is_instance_valid(actor) or not actor.is_visible_in_tree(): continue
		var who:String=sites.get(site,"")
		if who.is_empty():
			var group:int=["north","plaza","dock","court"].find(site.get_slice("/",0))
			if group<0: continue
			var i:int=int(site.get_slice("/",1))
			if group==0: i=i*2+int(site.get_slice("/",2))
			who="cit.%d.%03d"%[group,i]
			active[who]=core.eye().distance_to(actor.global_position)
		# Citizens.select excludes leased actors. Yield our ambient pose
		# before the player enters speaking range, including on a long frame.
		if not active.has(who): continue
		if active[who]<4.75:
			if cast.leases.get(site,{}).get("owner")==&"living_v4": cast.release(site,&"living_v4")
			continue
		if active[who]>9. or cast.leases.has(site) or gestures.get(who,-1)>t: continue
		var schedule:=life.pop.plan(who,t,weather)
		var gesture:=&""
		if schedule.activity=="shelter": gesture=&"adjust"
		elif schedule.region=="NOCTIS" and weather.chrono: gesture=&"survey"
		elif sites.has(site) and not life.event(who,"visit").is_empty(): gesture=&"hail"
		elif schedule.activity=="work": gesture=&"survey"
		if gesture and cast.request(site,&"living_v4",gesture,1.6): gestures[who]=t+1200

func _play_call(t:int):
	var c:=session_call
	var age:int=t-c.tick
	if core.atlas or c.gen!=generation or c.slot!=core.world.save_slot or not _online() or age<0 or age>=630 or not core.db.effective.has(c.id):
		_hang_up()
		return
	var part:=0 if age<240 else 1
	if part==c.part: return
	c.part=part
	var row:Array=Life.Letters.Threads.LINES[c.actor][c.topic]
	var speaker:String="Вы" if part==0 else Life.Book.PEOPLE[c.actor][0]
	if host.player.life: host.player.life.notify(speaker+" · "+row[1+part],3.8 if part==0 else 5.)
	phone_cue.emit(c.actor,c.id,"phone.start" if part==0 else "phone.reply",core.current_region())
	var film=host.get_node_or_null("CutsceneDirector")
	if part==0 and film and film.audio.audible and not film.audio.muted and AudioServer.get_bus_index("PhoneCall")>=0:
		if not chime:
			chime=AudioStreamPlayer.new()
			chime.bus=&"PhoneCall"
			chime.volume_db=-14.
			chime.stream=preload("res://native/interior_world/sound.gd").voice(620.,.29,.72)
			add_child(chime)
		chime.play()

func memories()->Array:
	var pages:=[]
	if core.atlas or not core.can_rest(): return pages
	var zone:String=Homes.HOUSES.get(host.player.interior_world.zone,"")
	if not zone: return pages
	var db=core.db
	var ticket:Dictionary=core.world.progress.get("return_ticket_v1",{})
	# Reading a live display must not expire the offer every clock tick.
	# Bind to the exact saved checkpoint, location, slot and generation;
	# a replacement checkpoint or different story chapter invalidates it.
	var checkpoint_key:=JSON.stringify({"checkpoint":db.checkpoint,"slot":core.world.save_slot,"region":core.current_region(),"story_log":ticket.get("log",[]).size()},"",true).sha256_text().left(24)
	var sequence:="%s.%d.%s"%[zone,db.generation,checkpoint_key]
	pages.append({"id":"mark."+sequence,"button":"Запомнить","title":"Точка главы",
		"body":"Сохранить состояние сектора, часы, знакомства и дом. Эта точка заменит прежнюю. Сюжетные ответы остаются в билете.",
		"question":"Заменить точку Отката?"})
	if not db.checkpoint.is_empty() and (db.tick>db.checkpoint.tick or db.events!=db.checkpoint.events):
		var before:={}
		for e in db.checkpoint.events: before[e.event_id]=true
		var names:=[]
		for w in Life.Book.PEOPLE:
			for stage in ["meet","pair","home","wedding","child","age","trade","outing"]:
				var entry:=life.event(w,stage)
				if entry and not before.has(entry.event_id):
					names.append(Life.Book.PEOPLE[w][0])
					break
		var people:=" · ".join(names)
		pages.append({"id":"macro."+sequence,"button":"Вернуться","title":"Макро-Откат",
			"body":"Отменятся изменения сектора, дома и встреч после точки. Уйдут незакреплённые вещи. Эхо, якоря и ответы в билете останутся."+(" Затронуты — "+people if people else ""),
			"question":"Вернуться к точке главы?"})
	if db.anchors.size()<Life.C.ANCHORS:
		for region in Life.Neighborhood.TRADES:
			var trade:Array=Life.Neighborhood.TRADES[region]
			var id:String="gift."+trade[5]
			var held:Dictionary=db.get_projection("item",id)
			if held.get("value")==1 and not db.anchors.has(id):
				pages.append({"id":"pin."+held.last,"gift":id,"button":"Закрепить","title":trade[1],
					"body":trade[4]+" Предмет останется при Макро-Откате. Занято %d из %d мест."%[db.anchors.size(),Life.C.ANCHORS],
					"question":"Занять постоянное место в Эхо?"})
	return pages
