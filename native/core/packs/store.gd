extends RefCounted
## One signed closure per transaction, never overlay a running generation.
## The active dictionary is assigned once, on a fresh cold reader.
const Archive=preload("media_archive.gd")
var scanning:Archive
var checked_archives:={}
var media:={}
const Catalog=preload("catalog.gd")
const Transfer=preload("transfer.gd")
const ROOT="user://wave4_media/v1"
var policy=Catalog.new()
var transfer=Transfer.new()
var active:={}
var pending:={}
var order:Array=[]
var candidate:={}
var cursor:=0
var error:=""
var state:="unavailable"
var total:=0
var download_budget:=0
var done:=0
var fallback_boot:=false
var recovery_needed:=false
var restoring:=false
var fallback:=false
var base:=ROOT

func _record(name:String) -> Dictionary:
	var path:=base.path_join(name)
	if not FileAccess.file_exists(path): return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>262144: return {}
	var j:=JSON.new()
	if j.parse(f.get_as_text())!=OK or not j.data is Dictionary: return {}
	return j.data

func _save(name:String, value:Dictionary) -> bool:
	var path:=base.path_join(name)
	var tmp:=path+".tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if not f or not f.store_string(JSON.stringify(value)): return false
	f.flush()
	if f.get_error()!=OK: return false
	f.close()
	return DirAccess.rename_absolute(tmp,path)==OK

func _fail(why:String) -> bool:
	if restoring and not fallback:
		fallback=true
		var previous:=_record("previous")
		if previous:return _start(previous)
	if restoring:recovery_needed=true
	error=why
	state="failed"
	return false

func begin(envelope:Dictionary,region:String,full:bool) -> bool:
	if state in ["queued","verify","downloading","staged","paused","ready"]: return false
	restoring=false
	fallback=false
	return _start({"manifest":envelope,"region":region,"full":full})

func cold_open() -> bool:
	if active or state!="unavailable": return false
	restoring=true
	return _start(_record("current"))

func _start(request:Dictionary) -> bool:
	error=""
	scanning=null
	checked_archives={}
	if not request.get("manifest") is Dictionary or not request.get("region") is String or not request.get("full") is bool:
		return _fail("no_catalog")
	candidate=policy.inspect(request.manifest)
	if candidate.is_empty(): return _fail(policy.error)
	# Reject an incompatible previous generation before PackedData acquires
	# any permanent names. A smaller install must not poison a repair.
	if Catalog.District.Cities.required():
		if not candidate.get("cities",false):return _fail("incomplete")
	if not restoring:
		for slot in ["current","previous"]:
			var prior_record:=_record(slot)
			if prior_record.get("manifest") is Dictionary:
				var prior:Dictionary=policy.inspect(prior_record.manifest)
				if prior and (candidate.generation<prior.generation or (candidate.generation==prior.generation and prior_record.manifest.payload!=request.manifest.payload)):
					return _fail("old_generation")
	order=Catalog.plan(candidate,request.region,request.full)
	if order.is_empty(): return _fail("incomplete")
	pending=request.duplicate(true)
	cursor=0
	total=0
	done=0
	download_budget=0
	for id in order:
		var row:Dictionary=candidate.rows[id]
		total+=int(row.bytes)
		if not restoring and candidate.get("cities",false):
			download_budget+=transfer.missing(_file(row),int(row.bytes))
	# Leave both previous and current intact. Reserve space for the entire
	# uninstalled closure, then recheck each write as free space can change.
	if download_budget>0:
		var free:int=transfer.space_probe.call() if transfer.space_probe.is_valid() else DirAccess.open("user://").get_space_left()
		if free<download_budget+Transfer.RESERVE:return _fail("space")
	return _next()

func _file(row:Dictionary) -> String:
	return base.path_join(row.sha256+"."+row.kind)

func _next() -> bool:
	scanning=null
	if cursor==order.size():
		state="staged"
		if restoring:
			for id in order: active[id]=_file(candidate.rows[id])
			media=checked_archives
			fallback_boot=fallback
			state="active"
		return true
	var row:Dictionary=candidate.rows[order[cursor]]
	if restoring and not FileAccess.file_exists(_file(row)): return _fail("missing")
	if not transfer.queue(base,row,not restoring and _file(row) not in active.values()): return _fail(transfer.reason)
	state=transfer.state
	return true

func tick() -> bool:
	if state not in ["queued","downloading","verify"]: return false
	if transfer.state=="failed": return _fail(transfer.reason)
	if transfer.state=="verify" and not transfer.step(): return _fail(transfer.reason)
	if transfer.state!="staged":
		state=transfer.state
		return true
	if transfer.row.kind=="pck":
		state="verify"
		if not scanning:
			scanning=Archive.new()
			if not scanning.begin(transfer.target,order[cursor],candidate.get("plates",false),policy.mobile,candidate.get("district",false)): return _fail("archive")
		if not scanning.step(): return _fail("entry")
		if scanning.remaining: return true
		checked_archives[order[cursor]]=scanning
		done+=transfer.received
		cursor+=1
		return _next()
	# Only allow native leaf formats. Never pass downloaded paths to ResourceLoader.
	var f:=FileAccess.open(transfer.target,FileAccess.READ)
	if not f: return _fail("missing")
	var header:=f.get_buffer(8)
	if transfer.row.kind=="png":
		if header.hex_encode()!="89504e470d0a1a0a": return _fail("format")
		f.big_endian=true
		if f.get_32()!=13 or f.get_buffer(4).get_string_from_ascii()!="IHDR": return _fail("format")
		for axis in 2:
			var px:=f.get_32()
			if px<1 or px>4096: return _fail("dimensions")
	elif header.slice(0,4).get_string_from_ascii()!="OggS": return _fail("format")
	f.close()
	done+=transfer.received
	cursor+=1
	return _next()

func publish_for_restart() -> bool:
	if state!="staged" or restoring: return false
	# A cold reader selects either complete snapshot, never a mix of generations.
	# Keep the verified boot selection even if current failed and previous was used.
	var old:=_record("current")
	if old and active.is_empty():
		# One damaged installation, no valid fallback. Repair the exact
		# signed set in place without rotating the only manifest.
		if not recovery_needed:return _fail("cold_open_required")
		if old==pending:
			state="ready"
			return true
		# Schema 4/5 may have been valid for the previous installed client.
		# Only a verified, strictly newer full closure may supersede it.
		var prior:Dictionary=policy.inspect(old.manifest) if old.get("manifest") is Dictionary else {}
		if not candidate.get("cities",false) or not prior.get("district",false) or prior.get("cities",false) or candidate.generation<=prior.generation:
			return _fail("cold_open_required")
	if not _save("journal",pending): return _fail("disk")
	if old and not fallback_boot:
		if not _save("previous",old): return _fail("disk")
	if not _save("current",pending): return _fail("disk")
	DirAccess.remove_absolute(base.path_join("journal"))
	state="ready"
	return true

# Abandon intent without deleting verified blobs or published snapshots.
# Paused partial bytes are keyed by digest and revalidated on the next request.
func cancel() -> bool:
	if restoring or state not in ["queued","downloading","verify","paused","staged","failed"]: return false
	transfer.pause()
	scanning=null
	checked_archives={}
	transfer=Transfer.new()
	pending={}
	candidate={}
	order=[]
	cursor=0
	done=0
	total=0
	download_budget=0
	error=""
	state="unavailable" if active.is_empty() else "active"
	return true

func pause():
	if state not in ["downloading","verify","queued"]: return
	transfer.pause()
	state="paused"

func resume() -> bool:
	if state!="paused": return false
	return _next()

func recycle(row:Dictionary, confirmed:bool) -> bool:
	if not confirmed or state not in ["active","ready"] or not row.has("sha256") or not row.has("kind"): return false
	if not row.sha256 is String or row.sha256.length()!=64 or not row.sha256.is_valid_hex_number(false) or row.kind not in ["png","ogg","pck"]: return false
	var path:=_file(row)
	if path in active.values(): return false
	for name in ["current","previous","journal"]:
		var rec:=_record(name)
		if not rec: continue
		if not rec.get("manifest") is Dictionary: return false
		var verified:Dictionary=policy.inspect(rec.manifest)
		if not verified: return false
		for item in verified.rows.values():
			if _file(item)==path: return false
	return DirAccess.remove_absolute(path)==OK

func progress() -> Dictionary:
	var n:int=done if cursor==order.size() else done+transfer.received
	return {"state":state,"error":error,"bytes":n,"total":total,"verified":done,
		"ready":state in ["ready","active"],"after_restart":state=="ready",
		"region":pending.get("region",""),"fallback":fallback_boot}

func media_bytes(id:String, key:String) -> PackedByteArray:
	if not media.has(id): return PackedByteArray()
	return media[id].read(key)
