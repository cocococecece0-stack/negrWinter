extends RefCounted
const Threads=preload("res://data/living_v4/dialogue/threads.gd")
const Pop=preload("population.gd")
const People=Pop.Book.PEOPLE
const DAY=Pop.DAY
const TRIPS={
	"alina":["В пекарню после смены","Северная, двор у остановки","Мы размочили сухари в чае. На дне чашки осталась звёздочка аниса."],
	"kira":["Прогулка у залива","первая площадь, у променада","На билете вместо времени Кира нарисовала две маленькие лодки."],
	"mei":["За лапшой","чайный двор у сада","Мэй и я просидели до закрытия. За соседним столом разучивали песню."],
	"vera":["Книжная прогулка","первый двор за аркой","В старом словаре нашёлся засушенный лист. Вера узнала дерево."],
	"nikita":["Чай по рации","дорожный пост М-1","Из рации было слышно, как щёлкает остывающая печка."],
	"ilya":["Дежурство вдвоём","решётка у первых Врат","Мы слушали ветер, пока внизу не зажглись фонари."]}
const RECEIPTS=["Отправлено","Прочитано","Печатает…","Ответ"]
static func flags(life,w:String,ctx:Dictionary)->Dictionary:
	var db=life.core.db
	var region:String=People[w][1]
	var h:=posmod(12+int(db.tick)/1800,24)
	var same:bool=ctx.region_id==region
	var photo:Dictionary=ctx.get("photo",{})
	return {"any":true,"early":h>=4 and h<11,"late":h>=19 or h<4,
		"storm":ctx.weather.get(region,false),"local":same,"away":not same,
		"photo":photo.get("region_id")==region and photo.get("timeline_id")==str(db.generation) and not photo.get("evidence",true) and photo.get("free_camera")==true and photo.get("actors")==[],
		"friend":not life.event(w,"friends").is_empty() or not life.event(w,"pair").is_empty() or not life.event(w,"outing").is_empty(),
		"trade":not life.event(w,"trade").is_empty(),"echo":not db.archive.is_empty(),"home":ctx.home,
		"outing":not life.event(w,"outing").is_empty(),"report":life.rumor(w)!=""}

# Stable for the same committed history and circumstance, even after a reload.
# Up to ten previous selections are excluded; twelve unconditional pairs suffice.
static func options(life,w:String,ctx:Dictionary)->Array:
	var active:=flags(life,w,ctx)
	var used:=[]
	for e in life.core.query_events({"target_ref":"life."+w+".post","kind":"choice","active":true},10):
		used.append(e.amount)
	var lines:Array=Threads.LINES[w]
	var salt:int=life.core.db.tick/DAY+life.core.db.generation+w.unicode_at(0)+(used[0]*7 if used else 0)
	var list:=[]
	for i in lines.size():
		if i in used: continue
		var tag:String=lines[i][0]
		if not active[tag]: continue
		var score:int={"photo":7,"report":6,"storm":5,"trade":4,"echo":4,"outing":4,"any":0}.get(tag,2)
		list.append([i,score,(salt+i*11)%lines.size()])
	list.sort_custom(func(a,b):return a[1]>b[1] if a[1]!=b[1] else a[2]<b[2])
	return [list[0][0],list[1][0] if list.size()>2 else list.back()[0]]

static func state(life,w:String,post:Dictionary)->int:
	var elapsed:int=life.core.db.tick-post.tick
	var delay:=22 if Pop.shift(life.pop.records[w],post.tick)==1 else 8
	return 0 if elapsed<120 else (1 if elapsed<(delay-3)*60 else (2 if elapsed<delay*60 else 3))

static func inbox(life,m:Dictionary,ctx:Dictionary,w:String,reply:Dictionary):
	var name:String=People[w][0]
	var post:Dictionary=life.event(w,"post")
	var rows:Array=Threads.LINES[w]
	var busy:=false
	if post and post.amount>=0 and post.amount<rows.size():
		var pair:Array=rows[post.amount]
		var step:=state(life,w,post)
		var status:String=RECEIPTS[step]
		busy=step<3
		var body:String="Вы · "+pair[1]
		if not busy: body+="\n"+name+" · "+pair[2]
		if not busy and life.event(w,"read").get("seq",0)<post.seq:
			m.unread+=1
			life.card(m,"messages",w,"read","read",name+" · "+status,body,"read",post.amount,[post])
		else: life.row(m,"messages","life.sms."+w,name+" · "+status,body)
	if not busy:
		for i in options(life,w,ctx):
			var pair:Array=rows[i]
			var photo:bool=pair[0]=="photo"
			var key:String=ctx.photo.ref if photo else ""
			life.card(m,"messages",w,"post","share" if photo else "reply","Написать "+Threads.NAMES[w][2],pair[1],"post",i,[reply],
				{"storylet":"%s.%02d"%[w,i],"proof":key,"turn":post.get("seq",0),"button":"Поделиться" if photo else "Отправить"})
	var call:Dictionary=life.event(w,"call")
	var now:int=life.core.db.tick
	var region:String=People[w][1]
	if call.is_empty() or now-call.tick>3600:
		var working:=Pop.shift(life.pop.records[w],now)==1
		if working: life.row(m,"contacts","life.busy."+w,name+" · на работе","Сейчас не могу говорить. Напиши, отвечу после смены.")
		else:
			var topic:=int(options(life,w,ctx).back())
			if rows[topic][0]=="photo": topic=now/1800%12
			# Contacts is now a read-only journal. Dispatch the same offer once
			# in the existing conversation, where PhoneOS exposes its answer button.
			life.card(m,"messages",w,"call","answer","Разговор с "+Threads.NAMES[w][4],rows[topic][1],"call",topic,[reply],{"button":"Позвонить","turn":call.get("seq",0)})
	var trip:Array=TRIPS[w]
	var plan:Dictionary=life.event(w,"plan")
	var outing:Dictionary=life.event(w,"outing")
	if not plan or plan.amount==0 or outing.get("seq",0)>plan.seq:
		if outing:
			life.row(m,"events","life.walk."+w,trip[0],trip[2]+("\nЗаписка в кармане до сих пор пахнет улицей." if now-outing.tick>=DAY else ""))
		if not outing or now-outing.tick>=DAY:
			life.card(m,"contacts",w,"plan","invite",trip[0]+" · "+name,"Встретимся в свободный час? Место — "+trip[1]+".","plan",1,[reply],{"turn":plan.get("seq",0)})
		return
	var hours:int=posmod(12+now/1800,24)
	var next_shift:int=People[w][5]
	var wait:int=now-plan.tick
	var weather:bool=ctx.weather.get(region,false) or life.core.get_projection("regional",region).get("closures",0)>0
	if weather or wait>DAY:
		life.card(m,"messages",w,"move","reply",name+" · перенесём?",("Давай переждём непогоду." if weather else "Сегодня мы разминулись.")+" Напиши, когда захочешь попробовать снова.","plan",0,[reply],{"turn":plan.seq,"button":"Перенести"})
	elif wait<480 or Pop.shift(life.pop.records[w],now)==1:
		life.row(m,"messages","life.wait."+w,name,("Прочитано · печатает…" if wait<480 else "До %02d:00 на смене. Потом могу отойти."%next_shift))
	elif w in ctx.near:
		life.card(m,"contacts",w,"outing","talk",trip[0],"У нас есть время. Побудем вместе?","outing",1,[plan])
	else:
		life.row(m,"messages","life.where."+w,name,"Сейчас %02d:00. Жду до следующей смены. Место встречи — "%hours+trip[1]+".")
	life.card(m,"notes",w,"canceltrip","decline","Отменить · "+trip[0],"Ничего страшного. Созвонимся в другой раз.","plan",0,[reply],{"turn":plan.seq})
