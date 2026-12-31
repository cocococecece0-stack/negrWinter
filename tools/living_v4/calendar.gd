extends SceneTree
## Cost of the schedule reducer only, no claims about renderer or resident GPU cost.
const Pop=preload("res://native/living_v4/population.gd")
const Pulse=preload("res://native/core/causal_v4/pulse.gd")
const Disk=preload("res://native/core/save_v4/codec.gd")
const Life=preload("res://native/living_v4/life.gd")
const C=Disk.C
func pct(values:Array,n:float):
	return values[ceili(n*values.size())-1]
func _initialize():
	var before:=OS.get_static_memory_usage()
	var p:=Pop.new()
	var changes:=[]
	var hashes:=[]
	var db=Disk.Ledger.new()
	for repeat in 2:
		var cost:=[]
		var total:=0
		for tick in range(0,Pop.DAY,30):
			var bad:bool=tick>=3600 and tick<10800
			var region:={"MOROZOV":bad,"AURELIA":bad,"NOCTIS":bad,"XINHAI":bad,"CORRIDORS":bad,"ATLAS":bad,"chrono":bad}
			var us:=Time.get_ticks_usec()
			var count:int=p.batch(tick,1,region)
			cost.append(Time.get_ticks_usec()-us)
			total+=count
			assert(count<=20 and p.batch(tick,1,region)==0)
			if tick%1800==0: changes.append(p.plan("kira",tick,region).activity)
		var image:=JSON.stringify(p.plans)
		hashes.append(image.sha256_text())
		cost.sort()
		print("DAY pass=",repeat," batches=",cost.size()," updated=",total," records=",p.plans.size()," usec p50/p95/p99/max=",pct(cost,.5),"/",pct(cost,.95),"/",pct(cost,.99),"/",cost.back()," static_delta=",OS.get_static_memory_usage()-before," sha256=",hashes.back())
		assert(p.plans.size()==334 and p.batch(7*Pop.DAY,1)==20)
	assert(hashes[0]==hashes[1] and "shelter" in changes)
	for w in Pop.Book.PEOPLE:
		var rec:Dictionary=p.records[w]
		var tick:=posmod(rec.start-12,24)*1800
		var storm:Dictionary={rec.region:true}
		assert(p.plan(w,tick,storm).anchor==Pop.REFUGE[rec.region][0])
	var pulse:=Pulse.new()
	var root_events:=[]
	for r in Pop.REGIONS:
		var row:={"region":r,"id":"corridors.axis.00" if r=="CORRIDORS" else r+".fixture","length":105.,"vehicle":true}
		var report:Dictionary=pulse.incident(db,row,"test."+r,"player","repair")
		assert(report.ok)
		assert(pulse.weather_hold(db,row,"front."+r,83).ok)
		root_events.append(report.ids[0])
		assert(db.get_projection("closure",row.id).count==2)
	pulse.advance(db)
	for r in Pop.REGIONS:
		assert(pulse.regional[r].fronts==1 and pulse.regional[r].orders==1 and pulse.regional[Pulse.SUPPLY[r]].delay>0)
	var independent:=db.submit_command(C.command("item","spare_key","NOCTIS","key"))
	assert(independent.ok and db.pin("spare_key"))
	db.mark()
	for i in C.ANCHORS-1:
		var item:String="gift."+Life.Neighborhood.PIN[i]
		assert(db.submit_command(C.command("item",item,"NOCTIS","award."+str(i))).ok and db.pin(item))
	assert(not db.pin("spare_key") and db.anchors.size()==6)
	for id in root_events:
		assert(db.restore(id).ok)
	db.advance(.5)
	pulse.next_pulse=0
	pulse.advance(db)
	for r in Pop.REGIONS:
		assert(pulse.regional[r].fronts==1 and pulse.regional[r].orders==0 and pulse.regional[Pulse.SUPPLY[r]].delay==83)
	db.advance(84.)
	var retired:int=db.compact()
	assert(retired>0 and db.archive.size()>=6 and db.anchors.size()==6)
	db=Disk.decode(Disk.encode(db))
	assert(db and db.macro())
	db=Disk.decode(Disk.encode(db))
	assert(db and db.get_projection("order","corridors.axis.00").value==1 and db.anchors.size()==6)
	for id in db.anchors:
		assert(db.get_projection("item",id).value==1 and not db.submit_command(C.command("item",id,"NOCTIS","clone."+id)).ok)
	print("W5_CALENDAR_PASS generation=",db.generation," anchors=",db.anchors.size()," retired=",retired," memories=",db.archive.size()," storms=6")
	quit()
