extends RefCounted
## One choice command per explicit interaction. No parallel RNG, diary, save format or clocks.
const C=preload("res://native/core/causal_v4/contract.gd")
const Pop=preload("population.gd")
const Book=Pop.Book
var pop:=Pop.new()
var core
var offers:={}
func event(w:String,stage:String)->Dictionary:
	var projection:Dictionary=core.get_projection("choice","life."+w+"."+stage)
	return {} if projection.is_empty() else core.db.by_id[projection.last].duplicate(true)
func row(m:Dictionary,tab:String,id:String,title:String,body:String,extra:Dictionary={}):
	var d:={"id":id,"title":title,"body":body}
	d.merge(extra)
	m[tab].append(d)
func card(m:Dictionary,tab:String,w:String,op:String,verb:String,title:String,body:String,stage:String,value:int,parents:Array,extra:Dictionary={}):
	var ids:=[]
	for p in parents:
		if not p.is_empty() and p.event_id not in ids: ids.append(p.event_id)
	var target:="life.%s.%s.%d.%s"%[w,op,value,("+".join(ids)).sha256_text().left(12)]
	row(m,tab,target,title,body,extra)
	m.actions[target]=[verb]
	offers[target]={"actor":w,"op":op,"verb":verb,"stage":stage,"amount":value,"causes":ids}
func rumor(w:String)->String:
	var who:Array=Book.PEOPLE[w]
	for e in core.query_events({"kind":"report","visibility":"public","active":true},12):
		var age:int=core.db.tick-e.tick
		if age<0 or age>5*Pop.DAY: continue
		if e.region_id==who[1] and age>=180: return "В сводке просили оставить проезд свободным. Бригада в пути."
		for other in who[6]:
			var friend:Array=Book.PEOPLE[other]
			if e.region_id==friend[1] and age>=480: return "%s передаёт, что там перекрыт проезд. Что произошло, пока не знает."%friend[0]
			if age<960: continue
			for next in friend[6]:
				if Book.PEOPLE[next][1]==e.region_id: return "Через знакомых дошло, что где-то задержали рейсы. Подробностей нет."
	return ""
func snapshot(ctx:Dictionary)->Dictionary:
	offers={}
	var m:={"slot":ctx.slot,"region_id":ctx.region_id,"timeline_id":str(core.db.generation),"revision":core.db.seq,"actions":{},"messages":[],"contacts":[],"events":[],"notes":[],"spark":[],"echo":[],"echo_open":false,"unread":0}
	var now:int=core.db.tick
	var partner:=""
	for w in Book.PEOPLE:
		if not event(w,"pair").is_empty(): partner=w
	for w in Book.PEOPLE:
		var p:Array=Book.PEOPLE[w]
		var seen:=event(w,"meet")
		var near:bool=w in ctx.near
		var id:String="life."+w
		if seen.is_empty():
			if near: card(m,"contacts",w,"meet","talk",p[0],"Познакомиться · "+p[7],"meet",1,[])
			continue
		row(m,"contacts",id+".contact",p[0],p[7])
		if not event(w,"pause").is_empty():
			row(m,"notes",id+".quiet","Пауза в общении · "+p[0],"Вы договорились не писать. История города продолжается.")
			continue
		card(m,"notes",w,"pause","stop_contact","Больше не писать · "+p[0],"Закрыть переписку в этом витке. Это не мешает пройти сюжет.","pause",1,[seen])
		if not ctx.online: continue
		var inv:=event(w,"inv")
		var visit:=event(w,"visit")
		var reply:=event(w,"reply")
		var pair:=event(w,"pair")
		var dinner:=event(w,"dinner")
		var home:=event(w,"home")
		var child:=event(w,"child")
		var age:=event(w,"age")
		if visit.is_empty():
			if inv.get("amount",0)==0: card(m,"messages",w,"invite","invite",p[0],"Предложить дружескую встречу.","inv",1,[seen,inv])
			else:
				# Determine availability at send time, not at redraw time; an
				# already delivered message cannot become pending on a shift change.
				var busy:bool=pop.plan(w,inv.tick).activity=="work"
				if now-inv.tick<(22 if busy else 8)*60: row(m,"messages",id+".pending",p[0],"Доставлено · на смене" if busy else "Доставлено · ждём ответа")
				elif ctx.weather.get(p[1],false): card(m,"messages",w,"remote","reply",p[0],p[9]+"\nОтветить звонком.","visit",2,[seen,inv])
				elif near: card(m,"messages",w,"visit","talk",p[0],p[8]+"\nВы рядом. Поздороваться.","visit",1,[seen,inv])
				else: row(m,"messages",id+".waiting",p[0],p[8])
				card(m,"notes",w,"cancel","decline","Перенести встречу · "+p[0],"Новое время можно выбрать позже.","inv",0,[inv])
			continue
		row(m,"events",id+".memory",p[0]+" · первая встреча",p[10] if visit.amount==1 else p[9])
		if reply.is_empty(): card(m,"messages",w,"reply","reply",p[0],"Поблагодарить за разговор.","reply",1,[visit])
		else: row(m,"messages",id+".day",p[0],Book.postcard(w,now/Pop.DAY))
		var gossip:=rumor(w)
		if gossip: row(m,"events",id+".news",p[0]+" · новость",gossip)
		if w not in Book.PARTNERS or reply.is_empty(): continue
		if pair.is_empty() and partner=="" and event(w,"friends").is_empty() and now-reply.tick>=Pop.DAY/4:
			card(m,"spark",w,"pair","invite","Согласиться на свидание · "+p[0],"«Мне хочется видеть тебя не только как друга. Ты тоже этого хочешь?» Можно остаться друзьями.","pair",1,[reply],{"known":true,"adult":true,"consent":true,"romance_allowed":true})
			card(m,"spark",w,"friends","decline","Остаться друзьями · "+p[0],"«Я дорожу нашими разговорами. Давай ничего не менять». Переписка и встречи остаются.","friends",1,[reply],{"known":true,"adult":true,"consent":true,"romance_allowed":true})
		if pair.is_empty() or not ctx.home: continue
		if dinner.is_empty():
			card(m,"notes",w,"dinner","invite","Пригласить на чай · "+p[0],"«Давай посидим на кухне. Сегодня можно никуда не спешить».","dinner",1,[pair])
		elif home.is_empty():
			row(m,"events",id+".mug","Вторая кружка","Чай давно кончился, а разговор нет.")
			if now-dinner.tick>=Pop.DAY: card(m,"notes",w,"home","reply","Решить жить вместе · "+p[0],"«Оставить здесь свой ключ? Только если мы оба этого хотим».","home",1,[dinner])
		elif child.is_empty():
			row(m,"events",id+".house","Наш дом","На холодильнике записка: «Не буди, если поздно».")
			if now-home.tick>=Pop.DAY: card(m,"notes",w,"child","reply","Открыть семейную главу: усыновление","Вы вдвоём решили стать родителями. Открыть первую страницу альбома? Можно остаться вдвоём.","child",1,[home])
		else:
			var stage:int=age.get("amount",0)
			row(m,"events",id+".album","Семейный альбом",Book.CHILD[stage])
			if stage<3: card(m,"notes",w,"age","reply","Следующая глава семейного альбома","Перелистнуть к следующему возрасту. Изменится семейная история, не часы всего мира.","age",stage+1,[child,age])
	for mem in core.db.archive:
		var id:String=mem.target_ref
		if not id.begins_with("life.") or not id.ends_with(".dinner"): continue
		var w:=id.get_slice(".",1)
		if not Book.PEOPLE.has(w): continue
		m.echo_open=true
		row(m,"echo","life.echo."+mem.event_id,"Вторая кружка · "+Book.PEOPLE[w][0],Book.PEOPLE[w][11],{"chrono_persistent":true,"timeline_id":m.timeline_id})
	return m
func request(input:Dictionary,ctx:Dictionary)->Dictionary:
	var rid=input.get("request_id","")
	var target=input.get("target_ref","")
	var reply:={"status":"rejected","request_id":rid}
	if not C.identifier(rid) or not C.identifier(target) or input.get("timeline_id")!=str(core.db.generation) or input.get("slot")!=ctx.slot or input.get("region_id")!=ctx.region_id or input.get("values",{})!={}: return reply
	var key:="living.%d.%s"%[core.db.generation,str(rid).sha256_text().left(32)]
	var prior:Dictionary=core.db.keys.get(key,{})
	if not prior.is_empty():
		if core.db.effective.has(prior.event_id) and target in prior.participants and input.get("kind") in prior.participants:
			reply.merge({"status":"accepted","event_id":prior.event_id,"duplicate":true},true)
		return reply
	snapshot(ctx)
	var opt:Dictionary=offers.get(target,{})
	if opt.is_empty() or input.get("kind")!=opt.verb: return reply
	var c:=C.command("choice","life."+opt.actor+"."+opt.stage,ctx.region_id,key,opt.amount,opt.causes,"all")
	c.participants=[target,opt.verb]
	c.visibility="private"
	if opt.stage=="dinner": c.merge({"visibility":"local","echo":true},true)
	var ack:Dictionary=core.submit_command(c)
	if ack.ok: reply.merge({"status":"accepted","event_id":ack.event_id},true)
	else: reply.reason=ack.get("error","unknown")
	return reply
