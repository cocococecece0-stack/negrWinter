extends Node
const Life=preload("life.gd")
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
	add_to_group("wave4_ui")
	for w in Life.Book.PEOPLE:
		var p:Array=Life.Book.PEOPLE[w]
		if p[2]!="radio": sites[p[2]]=w
	return true
func ui_abi()->String: return "nw.ui/1"
func _weather()->Dictionary:
	var out:={}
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
func context()->Dictionary:
	var near:=[]
	var dist:=distances()
	for w in dist:
		if dist[w]<=(6. if Life.Book.PEOPLE[w][2]=="radio" else 3.1): near.append(w)
	var region:String=core.current_region()
	var home:=false
	var online:=true
	if not core.atlas:
		var room=host.player.interior_world
		home=is_instance_valid(room) and room.inside and room.zone=="morozov/flat01"
		if region=="CORRIDORS" and core.network.zones.has("corridors.axis.01"):
			online=core.eye().distance_to(core.network.zones["corridors.axis.01"].point-G.SHIFT[host.districts.country.frame])>45.
	return {"slot":core.world.save_slot,"region_id":region,"near":near,"home":home,"online":online,"weather":_weather()}
func _physics_process(_dt:float):
	if not core or not core.db: return
	var t:int=core.db.tick
	if core.db.generation==generation and t>=next-30 and t<next: return
	next=t+30
	generation=core.db.generation
	life.pop.batch(t,generation,_weather())
	life.pop.tiers(distances(),t)
	if core.atlas: return
	var room=host.player.interior_world
	if not is_instance_valid(room) or not room.inside or room.zone!="morozov/flat01" or not room.active: return
	if not is_instance_valid(kitchen):
		kitchen=preload("kitchen.gd").new()
		kitchen.setup(room.active)
	var two:=false
	var album:=false
	for who in Life.Book.PEOPLE:
		two=two or not life.event(who,"dinner").is_empty()
		album=album or not life.event(who,"child").is_empty()
	kitchen.guest.visible=two
	kitchen.art.visible=album
func ui_snapshot(scope:Dictionary)->Dictionary:
	var ctx:=context()
	if scope.get("slot")!=ctx.slot or scope.get("region_id")!=ctx.region_id: return {}
	return life.snapshot(ctx)
func ui_request(req:Dictionary)->Dictionary:
	if core.world.incompatible_slot or core.world.has_meta("ticket_read_only") or core.world.batch_depth>0:
		return {"status":"unavailable","request_id":req.get("request_id","")}
	return life.request(req,context())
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
