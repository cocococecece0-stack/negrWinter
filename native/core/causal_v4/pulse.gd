extends RefCounted
## Domain projections. The active game's Climate remains the sole visual weather source.
const C=preload("contract.gd")
const T=60
const LABELS={"repair":"Ремонт","rescue":"Спасатели","patrol":"Патруль","medical":"Медики","masons":"Каменщики"}
const SUPPLY={"MOROZOV":"AURELIA","AURELIA":"XINHAI","XINHAI":"CORRIDORS","NOCTIS":"MOROZOV","CORRIDORS":"XINHAI","ATLAS":"NOCTIS"}
var regional:={}
var next_pulse:=0
var stamp:=-1

static func lifetime(row:Dictionary)->int:
	return ceili(row.length/(9. if row.vehicle else 1.9))+26

func advance(db):
	# Closed form catch-up. Work scales with the live orders, never elapsed days.
	if db.tick<next_pulse and stamp==db.generation: return
	stamp=db.generation
	next_pulse=(db.tick/T+1)*T
	regional.clear()
	for region in C.Regions.IDS:
		regional[region]={"world_sec":db.tick/T,"fronts":0,"orders":0,"closures":0,
			"delay":0,"reports":[],"service":[],"supply_count":0,"income":0}
	for kind in ["order","closure","front","delay","report","balance"]:
		for id in db.projections.get(kind,{}):
			var p:Dictionary=db.projections[kind][id]
			var e:Dictionary=db.by_id[p.last]
			var r:Dictionary=regional[e.region_id]
			match kind:
				"front": r.fronts+=1
				"closure": r.closures+=1
				"balance":
					if id=="shop."+e.region_id: r.income=p.value
				"delay":
					r.delay=maxi(r.delay,p.value)
					r.supply_count+=p.count
					# Both the bakery and the workshop take deliveries via M-1.
					# Count independent weather and road holds. Releasing either
					# cannot open the counter while the other still applies.
					if id.begins_with("corridors.") and e.region_id!="MOROZOV":
						regional.MOROZOV.supply_count+=p.count
				"order":
					r.orders+=1
					r.service.append(id)
				"report":
					if e.visibility=="public" and r.reports.size()<6: r.reports.append(id)

func status(db,id:String)->Dictionary:
	var order:Dictionary=db.get_projection("order",id)
	if order.is_empty(): return {}
	var e:Dictionary=db.by_id[order.last]
	var start:int=e.tick
	if order.count>1:
		# A second impact adds time, it cannot teleport a dispatched team.
		for ref in db.index.target_ref[id]:
			var prior:Dictionary=db.by_id[ref]
			if prior.kind=="order" and db.effective.has(ref):
				start=prior.tick
				break
	var elapsed:=float(db.tick-start)/T
	var travel:=maxf(1.,float(e.duration)/T-26.)
	var phase:="dispatch" if elapsed<2 else ("enroute" if elapsed<travel+2 else ("response" if elapsed<travel+9 else "repair"))
	return {"event_id":e.event_id,"phase":phase,"travel":clampf((elapsed-2.)/travel,0.,1.),
		"team":e.participants[0] if e.participants else "repair","seconds":ceili(float(e.duration+e.tick-db.tick)/T)}

func incident(db,row:Dictionary,key:String,observer:String,team:String,level:=1)->Dictionary:
	if not LABELS.has(team) or not C.identifier(observer): return db.fail("unowned")
	var id:String=row.id
	var region:String=row.region
	var duration:=lifetime(row)*T
	var hit:=C.command("impact",id,region,key,level)
	hit.participants=[observer]
	var sight:=C.command("witness",id,region,key+".seen",1,["@0"])
	sight.participants=[observer]
	var call:=C.command("order",id,region,key+".call",1,["@0","@1"],"all")
	call.participants=[team]
	var notice:=C.command("report",id,region,key+".news",1,["@1","@2"],"all")
	notice.visibility="public"
	var edge:String=row.get("edge",id)
	# An isolated wall fitting does not close an unrelated road.
	if edge.is_empty():
		for event in [hit,sight,call,notice]: event.duration=duration
		next_pulse=0
		return db.transaction([hit,sight,call,notice])
	var lane:=C.command("closure",edge,region,key+".lane",1,["@0"])
	var delay:=C.command("delay",id,SUPPLY[region],key+".slow",lifetime(row),["@4"])
	for event in [hit,sight,call,notice,lane,delay]: event.duration=duration
	var result:Dictionary=db.transaction([hit,sight,call,notice,lane,delay])
	next_pulse=0
	return result

func weather_hold(db,row:Dictionary,weather_id:String,seconds:int)->Dictionary:
	var src:=C.command("front",row.id,row.region,weather_id)
	var closure:=C.command("closure",row.id,row.region,weather_id+".lane",1,["@0"])
	var delay:=C.command("delay",row.id,SUPPLY[row.region],weather_id+".slow",seconds,["@1"])
	for e in [src,closure,delay]: e.duration=seconds*T
	next_pulse=0
	return db.transaction([src,closure,delay])
