extends RefCounted
## Read only, from the committed public report. A half-heard account is not
## witness testimony. The contact graph, not the player's romance, gates reach.
const Pop=preload("population.gd")
const People=Pop.Book.PEOPLE
const HOPS=[180,480,960]
const TTL=[5,3,1]
const CONFIDENCE=[92,65,37]
const TRADES={
	"MOROZOV":["alina","Ночная пекарня","Тёплые караваи на решётке. Отнести один на смену?","Мука не пришла. Алина печёт лепёшки из остатков.","На обороте пакета написали время ночного поезда.","bread"],
	"AURELIA":["kira","Бюро у воды","На вечернем катере осталось место. Передать выкройки на остров?","Чартер отложен. Выкройки будут ждать в сухом зале.","На пристани развесили паруса по твоей выкройке.","sail"],
	"XINHAI":["mei","Гараж у шлюза","Мэй чинит тележку торговца. Принести сухую обмотку?","Ворота закрыты. Новых ремней сегодня не будет.","На тележке снова звенят стаканчики. Один для тебя.","cup"],
	"NOCTIS":["vera","Антикварная лавка","У часов потерялась бирка. Сверить почерк с книгой Веры?","Ящик с часами остался на складе. Вера разбирает письма.","Хозяин нашёл часы по знакомой букве. Тебе оставили цепочку.","chain"],
	"CORRIDORS":["nikita","Попутная почта","У поста ждут письма с разъезда. Взять конверт для маяка?","Рейс задержан. Никита передал дежурным, где переждать.","На маяке вскрыли конверт. Обратно пришёл отпечаток ладони.","print"],
	"ATLAS":["ilya","Над облаками","Слышен звон из Ноктиса. Вернуть Илье позывной?","Ветер рвёт слова. Илья оставил приёмник включённым.","Вместе с твоим голосом вернулся стук из пустого вагона.","signal"]}
const PIN=["bread","sail","cup","chain","print","signal"]

static func report(core,who:String)->Dictionary:
	if who not in People: return {}
	for e in core.query_events({"kind":"report","visibility":"public","active":true},16):
		var age:int=core.db.tick-e.tick
		var queue:=[[who]]
		var visited:={who:true}
		while queue:
			var path:Array=queue.pop_front()
			var n:=path.size()-1
			if age<HOPS[n] or age>TTL[n]*Pop.DAY: continue
			var end:String=path.back()
			if People[end][1]==e.region_id:
				var root:Dictionary=e
				for i in 3:
					if root.causes.is_empty(): break
					root=core.db.by_id[root.causes[0]]
					if root.kind=="impact": break
				var text:="В сводке просят оставить проезд свободным. Бригада в пути."
				if n==1: text=People[end][0]+" передаёт, что там перекрыт проезд. Подробностей пока нет."
				if n==2: text="Через знакомых дошло, что где-то задержали рейсы. Не знаю, правда ли."
				return {"root_event_id":root.event_id,"report_id":e.event_id,"expires":e.tick+TTL[n]*Pop.DAY,
					"source":end,"via":path,"hops":n,"confidence":CONFIDENCE[n],"type":"bulletin" if n==0 else "hearsay","text":text}
			if n<2:
				for friend in People[end][6]:
					if not visited.has(friend):
						visited[friend]=true
						queue.append(path+[friend])
	return {}

static func business(life,m:Dictionary,ctx:Dictionary):
	var trade:Array=TRADES[ctx.region_id]
	var who:String=trade[0]
	var met:Dictionary=life.event(who,"visit")
	var closed:bool=ctx.weather.get(ctx.region_id,false)
	var supply:Dictionary=life.core.get_projection("regional",ctx.region_id)
	closed=closed or supply.get("delay",0)>0 or supply.get("closures",0)>0 or supply.get("supply_count",0)>0
	var service:Dictionary=life.event(who,"trade")
	var plan:=Pop.shift(life.pop.records[who],life.core.db.tick)
	var open:bool=not closed and plan==1
	var stock:=0 if closed else (2 if service else 1)
	m.business={"contact":who,"title":trade[1],"open":open,"stock":stock,"revenue":supply.get("income",0),
		"holds":supply.get("supply_count",0),"delay":supply.get("delay",0)}
	if met.is_empty() or not life.event(who,"pause").is_empty(): return
	if service:
		life.row(m,"events","life.trade."+who,trade[1],trade[4]+("\n"+trade[3] if closed else ""))
	elif closed: life.row(m,"events","life.closed."+who,trade[1],trade[3])
	elif not open: life.row(m,"events","life.shift."+who,trade[1],"Вернусь к %02d:00. Записка под дверью, можешь оставить ответ."%People[who][4])
	elif who in ctx.near:
		life.card(m,"contacts",who,"trade","help",trade[1],trade[2],"trade",1,[met])

# The item index is independent of the current shop, route and conversation.
# An anchored gift remains visible even if its originating shift was rewound.
static func pocket(life,m:Dictionary):
	m.pocket=[]
	for region in TRADES:
		var trade:Array=TRADES[region]
		var item:String="gift."+trade[5]
		if life.core.get_projection("item",item).get("value")==1:
			life.row(m,"pocket","life.pocket."+trade[0],trade[1],trade[4],{"count":1,"pinned":life.core.db.anchors.has(item)})
