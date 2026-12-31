extends RefCounted
## Everything here is projected from the authoritative slot ledger. Personal
## chapter jumps age this family only. No biological clock or player stats.
const Pop=preload("population.gd")
const Resolution=preload("res://native/campaign/resolution.gd")
const DAY=Pop.DAY
const VISIT_TICKS=60*60
const ROOMS=["panel","depot","studio","bay","canal","workshop","cell","attic"]
const NAMES=["Квартира на Северной","Лофт у гаража","Студия у площади","Верхний этаж над заливом","Комната над каналом","Мастерская у воды","Келья у арки","Мансарда у шпиля"]
const WINDOWS=["За окном фары на снегу. Радиатор начинает щёлкать.","Ключ от гаража рядом с чашкой. Пахнет резиной.","В окне отражаются огни бюро.","Чайки летят на уровне глаз.","По потолку бегут блики от канала.","Внизу захлопнули ворота мастерской.","Из-под арки доносится бой часов.","В цветном стекле на миг видны два шпиля."]
const AGES=["infant","child","teen","adult"]
const FAMILY=["Коляска у двери. Пройдёмся во дворе?","Взять альбом на рыбалку? В прошлый раз там были серебряные рыбы.","«Вы гуляйте, а я хочу порисовать у окна». Оставить карандаши?","«У меня место в мастерской. В субботу заеду за книгами». Помочь собраться?"]
const AFTER=["Первый снег лёг на капюшон коляски. Из-под одеяла виден крошечный кулак.","На листе четыре рыбы и один страшно довольный кот. Улов отпустили.","Под дверью автопортрет. «Только не отправляйте его в общий чат».","В прихожей стало больше места. На столе записка с приглашением на выставку."]
const HABITS={"coat":["Повесить куртку","Забрать куртку","С рукавов ещё капает вода."],
	"coffee":["Заварить кофе","Ополоснуть чашку","Кофе пахнет жжёным сахаром."],
	"decor":["Поставить золотую чашку","Вернуть голубую чашку","Свет лампы скользит по глазури."],
	"shower":["Согреться под душем","Убрать полотенце","За дверью шумит вода. Потом снова слышно улицу."]}

static func address(life)->String:
	var choice:Dictionary=life.event("house","base")
	return ROOMS[clampi(choice.get("amount",0),0,ROOMS.size()-1)]

static func domestic(life,m:Dictionary,ctx:Dictionary,partner:String):
	var zone:String=ctx.get("zone","panel")
	var room:=ROOMS.find(zone)
	var home:=address(life)
	var at_home:bool=ctx.home and home==zone
	var pet:Dictionary=life.event("house","cat")
	m.house={"id":home,"present":at_home,"pet_id":("cat."+pet.event_id if pet else ""),"partner":"","child_id":"","age":""}
	var together:=false
	if partner:
		var home_event:Dictionary=life.event(partner,"home")
		var child:Dictionary=life.event(partner,"child")
		together=not home_event.is_empty()
		if together:
			m.house.partner=partner
			m.house.family_id="family."+home_event.event_id
			m.house.married=not life.event(partner,"wedding").is_empty()
		if child:
			m.house.child_id="child."+child.event_id
			m.house.age=AGES[clampi(life.event(partner,"age").get("amount",0),0,3)]
	var story:Dictionary=ctx.get("story",{})
	if story.get("episode")=="free":
		var key:=Resolution.committed(story)
		if key in Resolution.TITLES:
			Resolution.after_visit(life,m,ctx,key)
			life.row(m,"events","life.free."+key,Resolution.TITLES[key],Resolution.reaction(story,together))
			if at_home and not life.event("house","afterword"):
				life.card(m,"notes","house","afterword","read","Записка после титров",Resolution.reaction(story,together),"afterword",Resolution.TITLES.keys().find(key),[])
	if not ctx.home or room<0: return
	if not at_home:
		life.card(m,"notes","house","movein","use",NAMES[room],WINDOWS[room]+" Перенести сюда семейные вещи? Прежняя комната останется доступной.","base",room,[],
			{"turn":life.event("house","base").get("seq",0),"confirm":"Перенести дом и питомца?","button":"Переехать"})
	else: life.row(m,"events","life.room."+zone,NAMES[room],WINDOWS[room])
	for stage in HABITS:
		var text:Array=HABITS[stage]
		var old:Dictionary=life.event(zone,stage)
		var on:int=clampi(old.get("amount",0),0,1)
		life.card(m,"notes",zone,stage,"use",text[on],text[2],stage,1-on,[],{"turn":old.get("seq",0),"button":text[on]})
	if not pet and zone in ["canal","workshop"]:
		if ctx.get("cat_ready",false):
			life.card(m,"notes","house","cat","invite","Рыжий сосед","У шлюза нашёлся ещё один кот. Он сам пришёл за тобой к двери. Оставим ему тёплое место дома?","cat",1,[],{"button":"Приютить"})
		else: life.row(m,"notes","life.cat.hint","Мокрые лапы","У шлюза кот с ключом. Подожди в двух шагах от него, пока он сам решит подойти.")
	if not at_home: return
	if pet:
		var stroke:Dictionary=life.event("house","stroke")
		if not stroke or life.core.db.tick-stroke.tick>1800:
			life.card(m,"notes","house","stroke","use","Рыжий сосед","Кот трётся о край стола. Протянуть ладонь?","stroke",1,[pet],{"turn":stroke.get("seq",0),"button":"Погладить"})
	if ctx.get("rest",false):
		var copy:="Поспать до семи утра. Смены и рейсы продолжатся."
		if together and not life.event(partner,"pause") and Pop.shift(life.pop.records[partner],life.core.db.tick)!=1:
			copy="«Останемся дома? Поставлю будильник на семь». Вдвоём встречаете утро."
		life.card(m,"notes","house","sleep","use","До утра",copy,"sleep",1,[],{"turn":life.event("house","sleep").get("seq",0),"button":"Отдохнуть","confirm":"Перейти к утру? Встречи могут пройти."})
	var visiting:=false
	for id in Pop.Book.PARTNERS:
		if life.event(id,"guest") and not life.event(id,"pause"): visiting=true
	for w in Pop.Book.PEOPLE:
		if not life.event(w,"visit") or life.event(w,"pause"): continue
		var report:Dictionary=life.Neighborhood.report(life.core,w)
		if report and w==partner and together: life.row(m,"events","life.home.news","Записка у двери","«Не жди к ужину. "+report.text+"»",{"account":report})
		if w==partner or visiting or ctx.weather.get(Pop.Book.PEOPLE[w][1],false): continue
		if Pop.Book.PEOPLE[w][1]==ctx.region_id and Pop.shift(life.pop.records[w],life.core.db.tick)!=1 and w in Pop.Book.PARTNERS:
			life.card(m,"contacts",w,"guest","invite",Pop.Book.PEOPLE[w][0]+" · на чай","«У меня есть полчаса. Можно зайду?»","guest",ROOMS.find(home),[life.event(w,"visit")],{"turn":life.event(w,"guest").get("seq",0),"button":"Позвать"})

static func family(life,m:Dictionary,w:String):
	var hub:Dictionary=life.event(w,"home")
	if not hub: return
	var now:int=life.core.db.tick
	var ring:Dictionary=life.event(w,"proposal")
	var union_event:Dictionary=life.event(w,"wedding")
	if not ring:
		life.card(m,"notes",w,"proposal","invite","После ужина","«Я хочу встретить с тобой ещё много зим. Если хочешь, давай поженимся».","proposal",1,[hub],{"button":"Согласиться"})
		life.card(m,"notes",w,"decline_ring","decline","Оставить всё как есть","«Мне дороги наши вечера. Больше ничего не нужно».","proposal",0,[hub])
	elif ring.amount==1 and not union_event and now-ring.tick>=DAY:
		var people:=[]
		var parents:=[ring]
		for other in Pop.Book.PEOPLE:
			if other==w or life.event(other,"pause"): continue
			var memory:Dictionary=life.event(other,"outing")
			if memory:
				parents.append(memory)
				people.append(Pop.Book.PEOPLE[other][0])
		var toast:="Двое у окна. Решили обойтись без гостей." if not people else "К столу присоединились друзья. "+" · ".join(people)
		life.card(m,"notes",w,"wedding","reply","Тихая свадьба",toast+" «Останешься на первый танец?»","wedding",people.size(),parents,{"confirm":"Обменяться кольцами?","button":"Сыграть свадьбу"})
	elif union_event: life.row(m,"events","life.union","Кольца на блюдце","Утром мы снова надели их. За окном начинался обычный день.")
	var child:Dictionary=life.event(w,"child")
	if child:
		var age:=clampi(life.event(w,"age").get("amount",0),0,3)
		var page:Dictionary=life.event(w,"page"+str(age))
		if not page:
			life.card(m,"notes",w,"family","talk","Воскресенье",FAMILY[age],"page"+str(age),age,[child,life.event(w,"age")],{"button":"Побыть вместе"})
		else: life.row(m,"events","life.page."+str(age),"Воскресенье",AFTER[age])
		return
	if now-hub.tick<DAY: return
	var plan:Dictionary=life.event(w,"parenthood")
	var wait:Dictionary=life.event(w,"wait")
	var news:Dictionary=life.event(w,"expect")
	if not plan:
		life.card(m,"notes",w,"talk_future","talk","Однажды за ужином","«Думаю о ребёнке. Готовы поговорить? Решать сегодня не нужно».","parenthood",1,[hub])
	if not plan or (plan.amount==1 and not news):
		life.card(m,"notes",w,"two","decline","Нам хорошо вдвоём","«Значит, так и останемся. А летом поедем к морю».","parenthood",0,[hub],{"turn":plan.get("seq",0),"button":"Остаться вдвоём"})
	if plan.get("amount")==0:
		life.row(m,"events","life.two","Планы на лето","Два билета на паром между страницами атласа.")
	elif plan and not wait:
		life.card(m,"notes",w,"wait","reply","Не всё получается сразу","«Возможно, у нас не будет своих детей. Можно взять паузу или поговорить об усыновлении. Я рядом».","wait",1,[plan],{"button":"Взять паузу"})
	elif wait and not news and now-wait.tick>=DAY:
		life.card(m,"notes",w,"expect","reply","Письмо через несколько лет","Другая глава нашей истории. Мы ждём ребёнка. Открыть страницу с коляской?","expect",1,[wait],{"button":"Читать вместе"})
	elif news and now-news.tick>=DAY:
		life.card(m,"notes",w,"birth","reply","Первое утро","Через несколько месяцев. Крошечная ладонь держится за палец. Мы учимся быть рядом.","child",2,[news],{"confirm":"Начать новую семейную главу?","button":"Встретить утро"})
