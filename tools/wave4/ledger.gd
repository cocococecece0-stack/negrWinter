extends SceneTree
const Ledger=preload("res://native/core/causal_v4/ledger.gd")
const C=Ledger.C
const Disk=preload("res://native/core/save_v4/codec.gd")
const Ghost=preload("res://native/core/causal_v4/ghost.gd")
var blocked:=0

func cmd(kind:String,key:String,amount:int=1,refs:Array=[],mode:="any")->Dictionary:
	return C.command(kind,"axis","CORRIDORS",key,amount,refs,mode)

func simulation(hz:int)->Dictionary:
	var l:=Ledger.new()
	var cb:=func(_e):
		if not l.submit_command(cmd("front","nested")).ok: blocked+=1
	l.committed.connect(cb)
	var tx:=l.transaction([
		cmd("front","storm",9),cmd("impact","crash",14),
		cmd("closure","bridge",1,["@0","@1"]),
		cmd("delay","delivery",0,["@0","@1"],"max"),
		cmd("order","dispatch",1,["@1"]), cmd("witness","report",1,["@1"]),
		cmd("balance","salary",320),cmd("balance","detour",-10,["@0","@1"],"all"),
		cmd("trust","composite",0,["@0","@1"],"sum"),cmd("choice","minimum",0,["@0","@1"],"min")])
	assert(tx.ok and l.seq==10 and l.get_projection("balance","axis").value==310)
	assert(l.get_projection("delay","axis").value==14 and l.get_projection("trust","axis").value==23)
	assert(l.get_projection("choice","axis").value==9)
	l.committed.disconnect(cb)
	assert(l.submit_command(cmd("front","storm",9)).duplicate)
	assert(not l.submit_command(cmd("front","storm",8)).ok)
	assert(not l.transaction([cmd("choice","unused"),cmd("front","cycle",1,["@1"])]).ok)
	assert(not l.submit_command(cmd("front","missing",1,["t1.e98"])).ok and l.seq==10)
	for frame in hz*13: l.advance(1./hz)
	assert(l.tick==780 and not l.restore(tx.ids[9],true).ok)
	var copy:=l.inspect(0)
	copy.balance.axis.value=-1
	assert(l.get_projection("balance","axis").value==310)
	for i in 100:
		var back:=l.restore(tx.ids[1])
		assert(back.ok and back.duplicate==(i>0))
	assert(l.archive.size()==1 and l.get_projection("closure","axis").value==1)
	assert(l.get_projection("delay","axis").value==9 and l.get_projection("trust","axis").value==9)
	assert(l.get_projection("order","axis").is_empty() and l.get_projection("balance","axis").value==320)
	assert(l.query_events({"region_id":"CORRIDORS","active":true,"kind":"impact"}).is_empty())
	l.mark()
	assert(l.submit_command(cmd("balance","purchase",-80)).ok)
	assert(l.submit_command(cmd("item","ticket")).ok)
	assert(not l.submit_command(cmd("item","double")).ok and l.pin("axis"))
	assert(not l.submit_command(cmd("item","spend",-1)).ok)
	var c:=l.submit_command(cmd("choice","answer"))
	assert(l.restore(c.event_id,true).ok)
	assert(l.restore(tx.ids[0]).ok and l.get_projection("closure","axis").is_empty())
	assert(l.macro() and l.generation==2)
	assert(l.get_projection("balance","axis").value==320 and l.get_projection("item","axis").value==1)
	assert(not l.submit_command(cmd("item","duplicate")).ok)
	var payload:=Disk.encode(l)
	var restored=Disk.decode(payload)
	assert(restored!=null and Disk.encode(restored)==payload)
	assert(restored.projections==l.projections and restored.archive==l.archive)
	return payload

func _initialize():
	var saved:=simulation(30)
	assert(saved==simulation(60) and blocked==20)
	var damaged:=saved.duplicate()
	damaged.body+=" "
	assert(Disk.decode(damaged)==null)
	for kind in ["cycle","duplicate","order","schema","key","truncated","anchor","grant","echo"]:
		var altered=JSON.parse_string(saved.body)
		var ev=altered.timeline_mutable.events
		match kind:
			"anchor": altered.chrono_persistent.anchors.axis="t7.e999"
			"grant": altered.chrono_persistent.anchors.axis=ev[0].event_id
			"echo": altered.chrono_persistent.archive.append(altered.chrono_persistent.archive[0])
			"cycle": ev[0].causes=["t1.e2"]
			"duplicate": ev[1].event_id=ev[0].event_id
			"order": ev.reverse()
			"schema": ev[0].schema_revision=18
			"key": ev[0].idempotency_key=ev[1].idempotency_key
			"truncated": ev[2].erase("owner_system")
		damaged.body=JSON.stringify(altered)
		damaged.sha256=damaged.body.sha256_text()
		assert(Disk.decode(damaged)==null)
	var ghost:=Ghost.new()
	for i in 500: ghost.record("morozov",i*6,Vector3(i,0,0),0.,"door.open" if i==400 else "item.coin")
	assert(ghost.count==450 and ghost.sample(0).is_empty())
	assert(ghost.sample(2403).point.x==400.5 and ghost.sample(2403,true).action=="door.open")
	assert(ghost.sample(2403,true).action=="" and ghost.sample(2409,true).action=="")
	var l:=Ledger.new()
	var memory:=OS.get_static_memory_usage()
	for n in 25:
		var rows:=[]
		for j in 60:
			var e:=cmd("front","f%d"%(n*60+j))
			e.duration=60
			rows.append(e)
		assert(l.transaction(rows).ok)
	var used:=OS.get_static_memory_usage()-memory
	print("LEDGER_BYTES rows=",l.events.size()," body=",Disk.encode(l).body.to_utf8_buffer().size()," static_delta=",used)
	assert(not l.submit_command(cmd("front","full")).ok)
	l.advance(1.)
	assert(l.compact()==1500 and not l.submit_command(cmd("front","f1")).ok)
	print("PASS causal graph, ownership, 100 retries, time 30/60, malformed saves, GhostRun, hash ",saved.sha256)
	quit()
