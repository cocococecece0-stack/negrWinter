extends RefCounted
## Bounded, plain JSON. The exact UTF-8 payload is authenticated against accidental damage
## before parsing its numbers. No object deserialisation, class or method names.
const Ledger = preload("../causal_v4/ledger.gd")
const C = Ledger.C
const FIELD := "causal_v4"
const MAX_BYTES := 4194304
const MAX_INT := 9007199254740991

static func encode(db:Ledger)->Dictionary:
	var timeline:={"tick":db.tick,"generation":db.generation,"seq":db.seq,
		"events":db.events,"checkpoint":db.checkpoint,"retired":db.retired}
	var chrono:={"archive":db.archive,"anchors":db.anchors}
	var body:=JSON.stringify({"timeline_mutable":timeline,"chrono_persistent":chrono})
	return {"schema_revision":C.REV,"body":body,"sha256":body.sha256_text()}

static func _rows(data:Dictionary,generation:int,seq:int)->bool:
	if not Ledger.integer(data.get("tick"),0,MAX_INT): return false
	data.tick=int(data.tick)
	if not data.get("events") is Array or data.events.size()>C.LIMIT: return false
	if not data.get("retired") is Dictionary or data.retired.size()>Ledger.RETIRED_LIMIT: return false
	var spent:={}
	for k in data.retired:
		if not C.identifier(k) or not Ledger.integer(data.retired[k],1,seq): return false
		data.retired[k]=int(data.retired[k])
		if spent.has(data.retired[k]): return false
		spent[data.retired[k]]=true
	var ids:={}
	var keys:={}
	var last_seq:=0
	var last_tick:=0
	var last_gen:=1
	for i in data.events.size():
		var e=data.events[i]
		if not e is Dictionary or e.size()!=Ledger.FIELDS.size()+Ledger.META.size(): return false
		for field in Ledger.FIELDS+Ledger.META:
			if not e.has(field): return false
		var c:=Ledger._command(Ledger.raw_command(e))
		if c.is_empty() or e.schema_revision!=C.REV or e.status not in ["active","undone"]: return false
		if not e.reversible and e.status!="active": return false
		if not Ledger.integer(e.seq,last_seq+1,seq) or not Ledger.integer(e.tick,last_tick,data.tick): return false
		if not Ledger.integer(e.timeline_id,last_gen,generation): return false
		last_seq=int(e.seq)
		if spent.has(last_seq): return false
		last_tick=int(e.tick)
		last_gen=int(e.timeline_id)
		if e.event_id!="t%d.e%d"%[last_gen,last_seq] or e.world_sec!=last_tick/Ledger.HZ: return false
		if keys.has(c.idempotency_key) or data.retired.has(c.idempotency_key): return false
		for ref in c.causes:
			if not ids.has(ref): return false
		keys[c.idempotency_key]=true
		ids[e.event_id]=true
		for k in Ledger.META: c[k]=e[k] if k in ["event_id","status"] else int(e[k])
		data.events[i]=c
	return true

# An anchored grant may have left the mutable branch. The ID must still
# name a grant in the issuing generation, never an unrelated current event.
static func _valid_id(id:Variant,generation:int,seq:int)->bool:
	if not C.identifier(id): return false
	var pair=id.split(".e")
	if pair.size()!=2 or not pair[0].begins_with("t"): return false
	var g:int=pair[0].substr(1).to_int()
	var n:int=pair[1].to_int()
	return g>0 and g<=generation and n>0 and n<=seq and id=="t%d.e%d"%[g,n]

# A sequence number is never recycled, even after a branch. Only status
# can differ for the same event on either side of a checkpoint.
static func _consistent(t:Dictionary,chrono:Dictionary)->bool:
	var identity:={}
	var issued:={}
	for part in [t,t.checkpoint]:
		if part.is_empty(): continue
		for k in part.retired:
			var number:int=part.retired[k]
			if identity.get(number,k)!=k: return false
			identity[number]=k
		for e in part.events:
			if identity.get(e.seq,e.idempotency_key)!=e.idempotency_key: return false
			identity[e.seq]=e.idempotency_key
			if issued.has(e.seq):
				var prev:Dictionary=issued[e.seq]
				if prev.event_id!=e.event_id or prev.tick!=e.tick or Ledger.raw_command(prev)!=Ledger.raw_command(e): return false
			issued[e.seq]=e
	for key in chrono.anchors:
		var ref:String=chrono.anchors[key]
		var source:Dictionary=issued.get(ref.get_slice(".e",1).to_int(),{})
		if not source.is_empty() and (source.event_id!=ref or source.kind!="item" or source.target_ref!=key or source.amount!=1): return false
	for memory in chrono.archive:
		var source:Dictionary=issued.get(memory.event_id.get_slice(".e",1).to_int(),{})
		if source.is_empty(): continue # Retained summary of an abandoned branch.
		if source.visibility=="private" or not (source.echo or source.kind in ["witness","report"]): return false
		for field in memory:
			if memory[field]!=source.get(field): return false
	return true

static func decode(payload:Variant)->Ledger:
	if not payload is Dictionary or payload.get("schema_revision")!=C.REV: return null
	var body=payload.get("body")
	if not body is String or body.length()>MAX_BYTES or body.to_utf8_buffer().size()>MAX_BYTES: return null
	if payload.get("sha256")!=body.sha256_text(): return null
	var parser:=JSON.new()
	if parser.parse(body)!=OK or not parser.data is Dictionary: return null
	var t=parser.data.get("timeline_mutable")
	var a=parser.data.get("chrono_persistent")
	if not t is Dictionary or not a is Dictionary: return null
	if not Ledger.integer(t.get("generation"),1,MAX_INT) or not Ledger.integer(t.get("seq"),0,MAX_INT): return null
	var db:=Ledger.new()
	db.generation=int(t.generation)
	db.seq=int(t.seq)
	if not _rows(t,db.generation,db.seq): return null
	if not a.get("anchors") is Dictionary or a.anchors.size()>C.ANCHORS: return null
	var grants:={}
	for id in a.anchors:
		var ref=a.anchors[id]
		if not C.identifier(id) or not _valid_id(ref,db.generation,db.seq) or grants.has(ref): return null
		grants[ref]=id
	for e in t.events:
		if grants.has(e.event_id):
			if e.kind!="item" or e.target_ref!=grants[e.event_id] or e.amount!=1 or e.status!="active": return null
			grants.erase(e.event_id)
	for ref in grants:
		if ref.begins_with("t%d.e"%db.generation): return null
	if not a.get("archive") is Array or a.archive.size()>Ledger.MEMORY_LIMIT: return null
	var harvested:={}
	for e in a.archive:
		if not e is Dictionary or e.size()!=5 or not C.identifier(e.get("event_id")) or not C.identifier(e.get("target_ref")): return null
		if not Ledger.integer(e.get("tick"),0,MAX_INT) or not e.get("region_id") in C.Regions.IDS or not C.OWNERS.has(e.get("kind")): return null
		if not _valid_id(e.event_id,db.generation,db.seq) or harvested.has(e.event_id): return null
		harvested[e.event_id]=true
		e.tick=int(e.tick)
	db.anchors=a.anchors
	db.archive=a.archive
	if not t.get("checkpoint") is Dictionary: return null
	if not t.checkpoint.is_empty():
		if not _rows(t.checkpoint,db.generation,db.seq) or t.checkpoint.tick>t.tick: return null
		db.events=t.checkpoint.events
		if db._evaluate(t.checkpoint.tick).is_empty(): return null
	if not _consistent(t,a): return null
	db.checkpoint=t.checkpoint
	db.tick=t.tick
	db.events=t.events
	db.retired=t.retired
	var result:=db._evaluate(db.tick)
	if result.is_empty(): return null
	db._reindex()
	db._apply(result,false)
	db.dirty=false
	return db
