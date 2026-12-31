extends SceneTree
## Production codec, no synthetic indexes. Events at the same tick must replay in seq order.
const Disk = preload("res://native/core/save_v4/codec.gd")
const Ledger = Disk.Ledger
const C = Ledger.C

func cmd(kind:String,key:String,parents:=[],mode:="any")->Dictionary:
	return C.command(kind,"m1","CORRIDORS",key,1,parents,mode)

func simulate(hz:int)->Dictionary:
	var db:=Ledger.new()
	var rain:=cmd("front","weather")
	rain.duration=60
	var batch:=db.transaction([rain,cmd("impact","crash"),cmd("closure","union",["@0","@1"]),
		cmd("delay","both",["@0","@1"],"all"),cmd("witness","news",["@1"]),
		cmd("balance","pay"),cmd("item","key")])
	assert(batch.ok and db.pin("m1"))
	var saved:=Disk.encode(db)
	var read:=db.inspect(0)
	read.balance.m1.value=0
	assert(Disk.encode(db)==saved)
	for i in 100:
		var result:=db.restore(batch.ids[1])
		assert(result.ok and result.duplicate==(i>0))
	assert(db.get_projection("closure","m1").value==1 and db.get_projection("delay","m1").is_empty())
	assert(db.compact()==2) # both + news. Union still pins the undone second cause.
	assert(db.by_id.has(batch.ids[1]) and db.archive.size()==1)
	db=Disk.decode(Disk.encode(db))
	assert(db!=null and db.restore(batch.ids[1]).duplicate)
	db.mark()
	for i in hz: db.advance(1./hz)
	assert(db.compact()==3 and db.events.size()==2 and db.retired.size()==5)
	assert(db.get_projection("closure","m1").is_empty() and not db.submit_command(cmd("impact","crash")).ok)
	assert(db.submit_command(cmd("balance","tip")).ok and db.macro())
	assert(db.get_projection("balance","m1").value==1 and db.get_projection("item","m1").value==1)
	assert(not db.submit_command(cmd("item","second")).ok)
	var payload:=Disk.encode(db)
	assert(Disk.encode(Disk.decode(payload))==payload)
	return payload

func _initialize():
	var saved:=simulate(30)
	assert(saved==simulate(60))
	for fault in ["alias","reused_seq","retired","archive","visibility"]:
		var doc=JSON.parse_string(saved.body)
		var t=doc.timeline_mutable
		match fault:
			"alias": t.checkpoint.events[0].target_ref="m2"
			"reused_seq": t.retired.another=t.events[0].seq
			"retired": t.retired.another=t.retired.news
			"archive": doc.chrono_persistent.archive[0].event_id=t.events[0].event_id
			"visibility": doc.chrono_persistent.archive[0].event_id=t.events[1].event_id
		var payload:=saved.duplicate()
		payload.body=JSON.stringify(doc)
		payload.sha256=payload.body.sha256_text()
		assert(Disk.decode(payload)==null)
	print("W5_DAG_PASS 30/60, 100 restores, union/all, compact, checkpoint, anchors, 5 invalid references ",saved.sha256)
	quit()
