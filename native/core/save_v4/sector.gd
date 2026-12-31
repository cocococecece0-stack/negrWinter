extends RefCounted
## Gameplay schema inside the original v1 sector envelope. Never write during a read.
const Disk = preload("codec.gd")
const VERSION := 3
const META := ["save_version","save_generation","save_sha256"]

static func future(data:Dictionary)->bool:
	if data.has("save_version") and not Disk.Ledger.integer(data.save_version,1,VERSION): return true
	var record=data.get(Disk.FIELD)
	return record is Dictionary and record.has("schema_revision") and record.schema_revision!=Disk.C.REV

static func encode(payload:Dictionary,generation:int)->String:
	payload.save_version=VERSION
	payload.save_generation=generation
	# Canonicalise through Godot's JSON number reader (ints become doubles).
	# Never hash the live Dictionaries or replace the caller's numeric values.
	var plain=JSON.parse_string(JSON.stringify(payload))
	if not plain is Dictionary: return ""
	payload.save_sha256=JSON.stringify(plain).sha256_text()
	return JSON.stringify(payload)

static func valid(data:Dictionary)->bool:
	if data.get("save_version",1)!=VERSION:
		return not data.has("save_sha256") and not data.has("save_generation")
	if not Disk.Ledger.integer(data.get("save_generation"),1,Disk.MAX_INT): return false
	if not data.has(Disk.FIELD) or not data.get("save_sha256") is String: return false
	var plain:=data.duplicate()
	plain.erase("save_sha256")
	return JSON.stringify(plain).sha256_text()==data.save_sha256

static func linked(events:Array,db:Disk.Ledger,counter:int)->bool:
	var last:=0
	var refs:={}
	for event in events:
		if not Disk.Ledger.integer(event.get("id"),last+1,counter-1): return false
		last=int(event.id)
		if not event.has("causal_event"): continue
		var ref=event.causal_event
		if not ref is String or refs.has(ref) or not db.by_id.has(ref): return false
		var row:Dictionary=db.by_id[ref]
		if row.kind!="impact" or row.idempotency_key!="field.%d"%last or row.status!="active": return false
		refs[ref]=true
	return true
