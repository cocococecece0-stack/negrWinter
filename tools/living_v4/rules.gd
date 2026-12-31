extends SceneTree
const Model=preload("res://native/living_v4/life.gd")
const Disk=preload("res://native/core/save_v4/codec.gd")
# Substitute only the writer/transport, not the actual persistence or rules.
class Port:
	var db=Disk.Ledger.new()
	func get_projection(kind,id):return db.get_projection(kind,id)
	func query_events(filter,limit):return db.query_events(filter,limit)
	func submit_command(cmd):return db.submit_command(cmd)
var port:=Port.new()
var life:=Model.new()
var checks:=0
var failures:=[]
var serial:=0
var ctx:Dictionary
func check(ok:bool,why:String):
	checks+=1
	if not ok:
		failures.append(why)
		push_error(why)
func context(w:String)->Dictionary: return {"slot":"slot_01","region_id":Model.Book.PEOPLE[w][1],"home":false,"weather":{},"online":true,"near":[w]}
func get_req(w:String,op:String)->Dictionary:
	life.snapshot(ctx)
	for id in life.offers:
		var opt:Dictionary=life.offers[id]
		if opt.actor==w and opt.op==op:
			serial+=1
			return {"slot":ctx.slot,"region_id":ctx.region_id,"timeline_id":str(port.db.generation),"request_id":"t."+str(serial),"target_ref":id,"kind":opt.verb}
	return {}
func act(w:String,op:String)->Dictionary:
	var req:=get_req(w,op)
	check(not req.is_empty(),"offered "+w+"/"+op)
	if req.is_empty():return {}
	var out:=life.request(req,ctx)
	check(out.status=="accepted","accepted "+op)
	var seq:int=port.db.seq
	var again:=life.request(req,ctx)
	check(again.status=="accepted" and again.get("duplicate",false) and port.db.seq==seq,"idempotent replay "+op)
	var wrong:=req.duplicate()
	wrong.kind="share"
	check(life.request(wrong,ctx).status=="rejected","altered replay "+op)
	return out
func _initialize():
	life.core=port
	var p:=life.pop
	check(p.order.size()==334 and p.records.size()==334,"unique IDs")
	for region in p.region_index: check(not p.region_index[region].is_empty(),"coverage "+region)
	for id in p.order:
		var e:Array=p.records[id].edges
		check(e.size()==2 and e[0]!=e[1] and p.records.has(e[0]) and p.records.has(e[1]),"stable acquaintance "+id)
	var shifts:={}
	for t in range(0,Model.Pop.DAY,30):
		check(p.batch(t,1)<=20,"budgeted tick")
		if t%1800==0: shifts[p.plan("alina",t).activity]=true
	check(p.plans.size()==334 and shifts.size()==3,"24h schedule")
	check(p.batch(Model.Pop.DAY*7,1)==20 and p.plan("alina",0)==p.plan("alina",Model.Pop.DAY*7),"7-day catchup")
	check(p.batch(3,2)==20 and p.plans.size()==20,"rewind invalidates plans")
	var ds:={}
	for i in 40: ds[p.order[i]]=i*2.
	var tiers=p.tiers(ds,0)
	check(tiers.values().count(0)==8 and tiers.values().count(1)==20,"pool boundaries")
	p.hold(p.order[0],1)
	ds[p.order[0]]=80
	check(p.tiers(ds,120)[p.order[0]]==0 and p.tiers(ds,400).get(p.order[0],2)!=0,"actor lease expiry")
	var samples:=0
	var all:={}
	for w in Model.Book.PEOPLE:
		var recent:=[]
		for d in 36:
			var line:=Model.Book.postcard(w,d)
			check(line not in recent and not ("{" in line),"repeat/grammar token")
			all[line]=true
			recent.append(line)
			if recent.size()>10: recent.pop_front()
			samples+=1
	check(all.size()==72,"72 unique authored lines")
	ctx=context("alina")
	var old:=get_req("alina","meet")
	ctx.near=[]
	check(life.request(old,ctx).status=="rejected","no remote stranger")
	ctx.near=["alina"]
	act("alina","meet")
	act("alina","invite")
	act("alina","cancel")
	act("alina","invite")
	ctx.online=false
	check(life.snapshot(ctx).messages.is_empty(),"offline")
	port.db.advance(26)
	ctx.online=true
	ctx.near=[]
	check(get_req("alina","visit").is_empty(),"true meeting proximity")
	ctx.weather={"MOROZOV":true}
	act("alina","remote")
	act("alina","reply")
	check(get_req("alina","pair").is_empty(),"no automatic romance")
	port.db.advance(181)
	# Commit the platonic fork on a disposable real ledger. It must remove
	# only romance invitations, not the contact/messages or original snapshot.
	var initial:=Disk.encode(port.db)
	act("alina","friends")
	var friends:=life.snapshot(ctx)
	check(get_req("alina","pair").is_empty() and not friends.contacts.is_empty() and not friends.messages.is_empty(),"friendship is an enduring valid choice")
	port.db=Disk.decode(initial)
	act("alina","pair")
	check(get_req("alina","dinner").is_empty(),"home proximity")
	ctx.home=true
	port.db.mark()
	act("alina","dinner")
	port.db.advance(721)
	act("alina","home")
	port.db.advance(721)
	act("alina","child")
	for i in 3: act("alina","age")
	check(get_req("alina","age").is_empty(),"four personal ages only")
	port.db=Disk.decode(Disk.encode(port.db))
	check(port.db!=null and life.event("alina","age").amount==3,"family roundtrip")
	var seq:int=port.db.seq
	port.db.inspect(port.db.tick)
	check(port.db.seq==seq,"read-only inspect")
	check(port.db.macro() and life.event("alina","child").is_empty() and not life.event("alina","pair").is_empty(),"macro restores household")
	check(life.snapshot(ctx).echo.size()==1 and life.event("alina","dinner").is_empty(),"echo survives")
	port.db=Disk.decode(Disk.encode(port.db))
	check(port.db!=null and life.snapshot(ctx).echo.size()==1,"archive after reload")
	check(life.request(old,ctx).status=="rejected","stale timeline rejected")
	for w in ["kira","mei","vera","nikita","ilya"]:
		ctx=context(w)
		act(w,"meet")
		act(w,"invite")
		port.db.advance(30)
		act(w,"visit")
		act(w,"reply")
		check(get_req(w,"pair").is_empty(),"never grant a second partner "+w)
	var report:=Disk.C.command("report","place.test","AURELIA","private.test")
	report.visibility="private"
	port.submit_command(report)
	port.db.advance(17)
	check(life.rumor("alina")=="","private report stays private")
	report.idempotency_key="public.test"
	report.visibility="public"
	var public_event=port.submit_command(report)
	port.db.advance(17)
	check(life.rumor("alina").begins_with("Кира"),"first hop")
	check(not life.rumor("vera").is_empty(),"second hop")
	port.db.restore(public_event.event_id)
	check(life.rumor("alina").is_empty(),"retired rumor no unsupported claim")
	var before:int=port.db.seq
	life.snapshot(ctx).messages.clear()
	check(not life.snapshot(ctx).messages.is_empty() and port.db.seq==before,"copy-only reads")
	print("LIVING_RULES checks=",checks," failures=",failures.size()," records=",p.records.size()," profiles=",p.region_index.size()," rotation_samples=",samples," distinct_authored=",all.size()," committed=",port.db.seq)
	quit(1 if failures else 0)
