extends RefCounted
## Integer fixed clock. Only the local scene advances it. An event never owns a Node.
const C = preload("contract.gd")
const ABI = C.ABI
const HZ := 60
const MEMORY_LIMIT := 64
const RETIRED_LIMIT := 4096
const FIELDS := ["kind","target_ref","region_id","owner_system","idempotency_key","amount","causes","mode","participants","visibility","duration","reversible","echo"]
const META := ["event_id","timeline_id","seq","tick","world_sec","status","schema_revision"]
signal committed(event:Dictionary)
signal projection_changed(domain:String,stable_id:String,diff:Dictionary)
signal rewind_started(transaction_id:String)
signal rewind_finished(transaction_id:String)

var tick:=0
var generation:=1
var seq:=0
var events:=[]
var archive:=[]
var anchors:={}
var checkpoint:={}
var retired:={}
var by_id:={}
var keys:={}
var children:={}
var index:={}
var projections:={}
var effective:={}
var expiry:=0
var busy:=false
var _fraction:=0.
var dirty:=false

static func fail(reason:String)->Dictionary:
	return {"ok":false,"error":reason}

static func integer(v,low:int,high:int)->bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(v) and v>=low and v<=high and int(v)==v

static func _command(input:Dictionary)->Dictionary:
	for k in input:
		if k not in FIELDS: return {}
	for k in ["kind","target_ref","region_id","owner_system","idempotency_key"]:
		if not C.identifier(input.get(k)): return {}
	if input.region_id not in C.Regions.IDS or C.OWNERS.get(input.kind)!=input.owner_system: return {}
	var row:=input.duplicate(true)
	row.merge({"participants":[],"visibility":"local","duration":0,"reversible":true,"echo":false,"mode":"any","causes":[],"amount":1})
	if not integer(row.amount,-1000000,1000000) or not integer(row.duration,0,5184000): return {}
	row.amount=int(row.amount)
	row.duration=int(row.duration)
	if row.kind=="item" and (absi(row.amount)!=1 or row.duration or not row.causes is Array or row.causes.size()>0): return {}
	if not row.mode in C.MODES or not row.visibility in C.ACCESS: return {}
	if not row.reversible is bool or not row.echo is bool: return {}
	for list in [row.participants,row.causes]:
		if not list is Array or list.size()>12: return {}
		var seen:={}
		for id in list:
			if not C.identifier(id) or seen.has(id): return {}
			seen[id]=true
	return row

static func raw_command(e:Dictionary)->Dictionary:
	var command:={}
	for k in FIELDS:
		if e.has(k): command[k]=e[k]
	return command

func _register(e:Dictionary):
	by_id[e.event_id]=e
	keys[e.idempotency_key]=e
	for parent in e.causes:
		if not children.has(parent): children[parent]=[]
		children[parent].append(e.event_id)
	for k in ["kind","region_id","target_ref","tick"]:
		if not index.has(k): index[k]={}
		if not index[k].has(e[k]): index[k][e[k]]=[]
		index[k][e[k]].append(e.event_id)

func _reindex():
	by_id.clear()
	keys.clear()
	children.clear()
	index.clear()
	for e in events: _register(e)

func query_events(filter:Dictionary={},limit:int=40)->Array:
	var out:=[]
	if limit<=0: return out
	var source:Array=events
	var narrowed:=false
	for key in filter:
		if index.has(key):
			var rows:Array=index[key].get(filter[key],[])
			if rows.size()<=source.size():
				source=rows
				narrowed=true
	for i in range(source.size()-1,-1,-1):
		var e:Dictionary=by_id[source[i]] if narrowed else source[i]
		var ok:=true
		for key in filter:
			if key=="active":
				if effective.has(e.event_id)!=filter[key]: ok=false
			elif not e.has(key) or e[key]!=filter[key]: ok=false
		if ok:
			out.append(e.duplicate(true))
			if out.size()>=mini(limit,C.LIMIT): break
	return out

func get_projection(domain:String,stable_id:String)->Dictionary:
	return projections.get(domain,{}).get(stable_id,{}).duplicate(true)

# Fold in sequence order. An absent parent differs from a present zero.
func _evaluate(at:int)->Dictionary:
	var result:={}
	var live:={}
	var due:=0
	for e in events:
		if e.tick>at: break
		if e.status!="active": continue
		var end:int=e.tick+e.duration
		if e.duration:
			if at>=end: continue
			if due==0 or end<due: due=end
		var parents:=[]
		for parent in e.causes:
			if live.has(parent): parents.append(live[parent])
		if e.causes.size() and (parents.is_empty() or (e.mode=="all" and parents.size()!=e.causes.size())): continue
		var value:int=e.amount
		if not parents.is_empty():
			match e.mode:
				"max": value+=int(parents.max())
				"min": value+=int(parents.min())
				"sum":
					for v in parents: value=clampi(value+v,-10000000,10000000)
		value=clampi(value,-10000000,10000000)
		live[e.event_id]=value
		if not result.has(e.kind): result[e.kind]={}
		var group:Dictionary=result[e.kind]
		if not group.has(e.target_ref): group[e.target_ref]={"value":0,"count":0,"last":""}
		var p:Dictionary=group[e.target_ref]
		match e.kind:
			"closure","order","report","witness": p.value=1
			"front","choice": p.value=value
			"delay": p.value=maxi(value,p.value)
			"item":
				p.value+=value
				if p.value not in [0,1]: return {}
			_: p.value+=value
		p.count+=1
		p.last=e.event_id
	for id in result.get("trust",{}):
		result.trust[id].value=clampi(result.trust[id].value,-100,100)
	for id in anchors:
		if not result.has("item"): result.item={}
		if not result.item.has(id): result.item[id]={"value":1,"count":0,"last":anchors[id]}
		else: result.item[id].value=1
	return {"state":result,"live":live,"expiry":due}

func _apply(snapshot:Dictionary,notify:=true):
	var before:=projections
	projections=snapshot.state
	effective=snapshot.live
	expiry=snapshot.expiry
	dirty=true
	if not notify: return
	var domains:=before.duplicate()
	domains.merge(projections)
	for kind in domains:
		var ids:Dictionary=before.get(kind,{}).duplicate()
		ids.merge(projections.get(kind,{}))
		for id in ids:
			var old:Dictionary=before.get(kind,{}).get(id,{})
			var now:=get_projection(kind,id)
			if now!=old: projection_changed.emit(kind,id,{"before":old.duplicate(true),"after":now})

func submit_command(command:Dictionary)->Dictionary:
	return transaction([command])

func transaction(commands:Array)->Dictionary:
	if busy or commands.is_empty() or commands.size()>64: return fail("busy_or_size")
	var pending:=[]
	var issued:=[]
	var reserved:={}
	var staged:={}
	for input in commands:
		if not input is Dictionary: return fail("type")
		var copy:Dictionary=input.duplicate(true)
		if copy.get("causes") is Array:
			for i in copy.causes.size():
				var ref=copy.causes[i]
				if ref is String and ref.begins_with("@"):
					var n:String=ref.substr(1)
					if not n.is_valid_int() or n.to_int()<0 or n.to_int()>=issued.size(): return fail("cause")
					copy.causes[i]=issued[n.to_int()]
		var e:=_command(copy)
		if e.is_empty(): return fail("schema")
		var key:String=e.idempotency_key
		if retired.has(key): return fail("retired")
		var prior:Dictionary=keys.get(key,reserved.get(key,{}))
		if not prior.is_empty():
			if raw_command(prior)!=e: return fail("key_conflict")
			issued.append(prior.event_id)
			continue
		for ref in e.causes:
			if not by_id.has(ref) and not staged.has(ref): return fail("unknown_cause")
		if e.kind=="item" and anchors.has(e.target_ref): return fail("anchored")
		var no:=seq+pending.size()+1
		var id:="t%d.e%d"%[generation,no]
		e.merge({"event_id":id,"timeline_id":generation,"seq":no,"tick":tick,"world_sec":tick/HZ,"schema_revision":C.REV,"status":"active"})
		pending.append(e)
		reserved[key]=e
		staged[id]=true
		issued.append(id)
	if not pending.is_empty():
		if events.size()+pending.size()>C.LIMIT: return fail("capacity")
		var depth:=events.size()
		events.append_array(pending)
		var snapshot:=_evaluate(tick)
		if snapshot.is_empty():
			events.resize(depth)
			return fail("ownership")
		busy=true
		seq+=pending.size()
		for e in pending: _register(e)
		_apply(snapshot)
		for e in pending: committed.emit(e.duplicate(true))
		busy=false
	return {"ok":true,"event_id":issued.back(),"ids":issued,"duplicate":pending.is_empty()}

func advance(dt:float):
	if busy or not is_finite(dt) or dt<=0.: return
	_fraction+=minf(dt,86400.)*HZ
	var delta:=floori(_fraction+.0000001)
	_fraction-=delta
	tick+=delta
	if expiry and tick>=expiry:
		busy=true
		_apply(_evaluate(tick))
		busy=false

func inspect(at_tick:int)->Dictionary:
	if at_tick<0 or at_tick>tick: return {}
	return _evaluate(at_tick).get("state",{})

func _harvest(prior:Dictionary,next:Dictionary):
	for id in prior:
		if next.has(id) or not by_id.has(id): continue
		var e:Dictionary=by_id[id]
		if e.visibility=="private" or not (e.echo or e.kind in ["report","witness"]): continue
		var memory:={"event_id":id,"target_ref":e.target_ref,"region_id":e.region_id,"tick":e.tick,"kind":e.kind}
		if memory not in archive: archive.append(memory)
		if archive.size()>MEMORY_LIMIT: archive.pop_front()

func restore(event_id:String,short_window:=false)->Dictionary:
	if busy or not by_id.has(event_id): return fail("unknown")
	var e:Dictionary=by_id[event_id]
	if e.status=="undone": return {"ok":true,"duplicate":true}
	if not e.reversible or e.event_id in anchors.values(): return fail("locked")
	if short_window and (tick-e.tick>12*HZ or e.kind not in ["choice","impact"]): return fail("window")
	e.status="undone"
	var next:=_evaluate(tick)
	if next.is_empty():
		e.status="active"
		return fail("ownership")
	busy=true
	rewind_started.emit(event_id)
	_harvest(effective,next.live)
	_apply(next)
	rewind_finished.emit(event_id)
	busy=false
	return {"ok":true,"duplicate":false}

func pin(id:String)->bool:
	if busy or anchors.has(id) or anchors.size()>=C.ANCHORS: return false
	var item:=get_projection("item",id)
	if item.get("value")!=1: return false
	anchors[id]=item.last
	dirty=true
	return true

func mark():
	if busy: return
	checkpoint={"tick":tick,"events":events.duplicate(true),"retired":retired.duplicate()}
	dirty=true

func macro()->bool:
	if busy or checkpoint.is_empty(): return false
	busy=true
	var token:="branch.%d"%(generation+1)
	rewind_started.emit(token)
	var old:=events
	events=checkpoint.events.duplicate(true)
	tick=checkpoint.tick
	_fraction=0.
	generation+=1
	var next:=_evaluate(tick)
	_harvest(effective,next.live)
	retired=checkpoint.retired.duplicate()
	_reindex()
	_apply(next)
	rewind_finished.emit(token)
	busy=false
	return true

# Only retire closed, disconnected subgraphs. A live descendant protects all its
# inputs, even if a sibling alone currently keeps an OR projection active.
func compact(references:Array=[])->int:
	if busy: return 0
	var keep:=effective.duplicate()
	for ref in references: keep[ref]=true
	for ref in anchors.values(): keep[ref]=true
	# A command cannot gain parents later. An unsupported descendant can
	# only return via macro(), which reinstates its own checkpoint rows.
	# Reserve external tombstones in reverse order before dropping inputs.
	var budget:=RETIRED_LIMIT-retired.size()
	for i in range(events.size()-1,-1,-1):
		var e:Dictionary=events[i]
		if not keep.has(e.event_id) and not e.idempotency_key.begins_with("local.incident."):
			if budget>0: budget-=1
			else: keep[e.event_id]=true
		if keep.has(e.event_id):
			for parent in e.causes: keep[parent]=true
	var left:=[]
	for e in events:
		if keep.has(e.event_id): left.append(e)
		elif not e.idempotency_key.begins_with("local.incident."): retired[e.idempotency_key]=e.seq
	var count:=events.size()-left.size()
	if count:
		events=left
		_reindex()
		expiry=_evaluate(tick).expiry
		dirty=true
	return count
