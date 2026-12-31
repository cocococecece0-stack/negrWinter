extends RefCounted
## Optional investigations. The item, interpretation and relationship live
## together in a single ordinary sector history record per case. No new slot
## format, character clones, per-frame disk writes or changes to story flags.
const O = preload("../interface/options.gd")
const G = preload("skin.gd")
const Residents = preload("res://native/living/residents.gd")
const Walker = preload("res://native/aurelia_walker.gd")
const CITIES := ["Морозов","Аурелия","Синьхай","Ноктис"]
const TITLES := ["Минута до отправления","Чужая пометка","Свет по накладной","Клеймо часовщика"]
const PEOPLE := ["Пассажир с Северной","Читательница","Смотритель павильона","Фонарщица"]
const MEET := [Vector3(-9.45,1,31.28),Vector3(7971,1,16),Vector3(12034,1,36.12),Vector3(15998,1,84)]
const WHERE := ["Северная · ретранслятор","Биржа · читальный зал","Павильон фонарей · южный берег","Улица Фонарей · мастерская"]
const ITEMS := ["Обрывок билета","Поля каталога","Грузовая бирка","Латунная матрица"]
const INTRO := [
	"Поезд ушёл, а в динамике всё ещё её голос. На билете две частоты. Которую сверим с записью?",
	"В каталоге две карточки подписаны одной рукой. Какая запись Лики вам нужна?",
	"С Верфи пришёл ящик. Бирка читается только на свету. Проверишь пломбу или номер партии?",
	"Литеры на донышке фонаря идут задом наперёд. Снимешь оттиск воском или углём?"]
const OPTIONS := [["Станционный эфир","Частота телебашни"],["О западном сигнале","О голосе в эфире"],["Оттиск пломбы","Номер партии"],["Восковой слепок","Угольный оттиск"]]
const NOTES := [
	["Под штампом проступила единица. Сверь время с объявлением на Старом вокзале.","Сквозь бумагу видны витки антенны. Сверь запись на Телецентре."],
	["Самописец ведёт на запад. В архиве найди запись района с учебными корпусами.","В эфире чужой рейс. Проверь запись района с телевизионной башней."],
	["На пломбе след крюка. Возьми экспресс на Верфь и сравни профиль с работающим тельфером.","На бирке стоит номер блока 02. Проверь, питает ли он тельфер на Верфи."],
	["На воске видны зубцы колеса. Сверь их с механизмом в Часовой.","На бумаге проявилась обратная буква. Сравни её с литерой работающего пресса."]]
const OUTCOMES := [["Время на двух билетах совпало.","Позывной записан с антенны."],["В каталоге отмечен самописец.","Объявление опознано в записи."],["Профиль крюка совпал с оттиском.","Питание партии 02 проверено."],["Метка принадлежала часовщику.","Печатник узнал оборот литеры."]]
const KEY := "field_notes/v1/"
var scene
var index := 0
var page := 0
var action := ""
var tip := ""
var message := ""
var focus := Vector3.INF
var stage := 0
var pick := 0
var selected := -1
var primary := ""
var progress_title := ""
var objective := ""
var unread := false

func _init(owner):
	scene = owner

func record(i: int) -> Dictionary:
	var data: Dictionary = scene.world.states.get(KEY+str(i),{})
	if data.get("v",0)!=1 or not typeof(data.get("stage")) in [TYPE_FLOAT,TYPE_INT]: return {}
	# JSON numbers return as floats. Array.has compares variant types strictly.
	if typeof(data.get("pick")) not in [TYPE_FLOAT,TYPE_INT]: return {}
	if data.pick!=0 and data.pick!=1: return {}
	if data.stage<1 or data.stage>4 or data.stage!=int(data.stage): return {}
	return data

func advance(next: int, choice: int):
	var world = scene.world
	var id := KEY+str(index)
	if not world.states.has(id):
		world.states[id]={}
		world.baseline[id]={}
	world.set_object_state(id,{"v":1,"stage":next,"pick":choice,"read":next>=3,"met":true})
	stage = next
	pick = choice
	unread = true
	message = ""
	selected = index if stage!=4 else -1

func contact_name(i:int)->String:
	# North commuter 0 is also the quest giver. Other story roles may
	# share a district without sharing an actor, especially at the docks.
	if i==0 and scene:
		var core=scene.get_node_or_null("CausalWorld")
		if core and core.get_projection("choice","life.alina.meet").get("value",0)>0:
			return preload("../living_v4/life.gd").Book.PEOPLE.alina[0]
	return PEOPLE[i]

func person(i: int):
	var city = scene.districts
	match i:
		0:
			if city.district!=0: return null
			for group in city.get_children():
				if group is Residents and group.district==0 and group.get_child_count()>0: return group.get_child(0)
		1:
			if city.aurelia and city.chapter.zone(scene.player.position-city.chapter.HUB)==0:
				return city.chapter.walkers.get(city.chapter.Flow.Visit.SLOT)
		2:
			var tile = city.tiles.get(Vector2i(120,0))
			var hall = tile.get_node_or_null("Port") if tile else null
			if hall:
				for who in hall.get_children():
					if who is Walker: return who
		3:
			if city.night_city: return city.night_city.streets.actors[0]
	return null

func accessible(point: Vector3, radius: float, person_node=null) -> bool:
	var start: Vector3 = scene.player.global_position+Vector3.UP*.38
	if start.distance_to(point)>radius: return false
	var q := PhysicsRayQueryParameters3D.create(start,point,1,[scene.player.get_rid()])
	var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.position.distance_to(point)<.38 or (person_node!=null and person_node.is_ancestor_of(hit.collider))

func track(chart):
	var city = scene.districts
	var p: Vector3 = scene.player.position
	var new_index := clampi(city.district-7,0,3) if city.active else 0
	if index!=new_index:
		index=new_index
		page=index
		selected=-1
	var data := record(index)
	stage = int(data.get("stage",0))
	pick = int(data.get("pick",0))
	action=""
	tip=""
	focus=Vector3.INF
	primary=chart.goal_name
	progress_title=chart.chapter
	objective = "Встреться · "+contact_name(index)
	if not city.active:
		objective="Передай сигнал и открой районы"
		return
	var actor = person(index)
	if actor and actor.is_visible_in_tree():
		focus=actor.global_position+Vector3.UP*1.34
		if accessible(focus,3.15,actor):
			action="DIALOG"
			tip="Поговорить · "+contact_name(index)
	else: focus=MEET[index]
	if chart.aboard:
		action=""
		return
	if stage==1:
		match index:
			0:
				focus=city.relay(0)+Vector3.UP
				objective="Сними запись на Северной"
				if city.signals&1 and p.distance_to(focus)<2.8: _offer("Сверить билет")
			1:
				focus=Vector3(7971,1,31.5)
				objective="Открой каталог на Бирже"
				var v = city.chapter.nearby_venue()
				if v and v.district==0 and v.control(p)==1:
					if v.lit: _offer("Осмотреть помету")
					else: objective="Включи свет у входа"
			2:
				focus=Vector3(12026,1,35)
				objective="Зажги фонари павильона"
				var hall = city.canal.port(city)
				if hall and hall.index==1 and hall.powered and hall.nearby(scene.player)==1: _offer("Осмотреть бирку")
			3:
				focus=Vector3(16000,1,88)
				objective="Запусти фонарную мастерскую"
				if city.night_city.streets.bits&1 and p.distance_to(focus)<1.95: _offer("Снять клеймо")
	elif stage==2:
		focus=Vector3.INF
		objective="Прочти улику в инвентаре"
	elif stage==3:
		match index:
			0:
				var station := 1 if pick==0 else 5
				focus=city.relay(station)+Vector3.UP
				objective="Атлас · "+city.NAMES[station]
				if city.signals&(1<<station) and p.distance_to(focus)<2.8: _offer("Сопоставить эфир")
			1:
				focus=Vector3(7971,1,31.5)
				objective="Выбери запись на пульте"
				var v = city.chapter.nearby_venue()
				if v and v.district==0 and v.control(p)==1 and v.mode==4+pick and v.lit: _offer("Сверить запись")
			2:
				var at_yard := p.z>245.
				var power: bool = (city.line.grid&2)!=0
				focus=Vector3(12011.4,1,-300 if p.z< -165 else 32) if not at_yard else Vector3(12024 if power else 11980,1,300)
				objective="Экспресс → Верфь" if not at_yard else ("Проверь тельфер" if power else "Подключи подстанцию")
				if city.canal.step<3:
					focus=city.canal.target()
					objective="Пройди маяки канала"
				elif power and city.line.machines&2 and at_yard and city.line._site(scene.player): _offer("Сверить маркировку")
			3:
				var room := 1+pick
				focus=Vector3(16000+100*room,1,88)
				objective="Сравни · "+str(city.night_city.streets.ROOMS[room])
				if city.night_city.streets.bits&(1<<room) and p.distance_to(focus)<1.95: _offer("Сравнить клеймо")
	elif stage==4:
		focus=Vector3.INF
		objective=OUTCOMES[index][pick]
	if focus.is_finite() and focus.distance_to(p)<240.: chart.marks[TITLES[index]]=chart.flat(focus)
	else: chart.marks.erase(TITLES[index])
	if selected==index or (selected==-1 and stage in [1,2,3]):
		chart.goal3=focus
		chart.goal_name=objective

func _offer(label: String):
	action="TAKE" if stage==1 else "MATCH"
	tip=label

func choose(ui,key: String):
	match key:
		"ACCEPT0","ACCEPT1":
			if stage!=0: return
			advance(1,int(key=="ACCEPT1"))
			ui.chart.place_pin(scene,Vector2.INF)
			ui.close()
		"TAKE":
			if stage!=1: return
			advance(2,pick)
			page=index
			ui.open("BAG")
		"READ":
			if page==index and stage==2:
				advance(3,pick)
				ui.chart.place_pin(scene,Vector2.INF)
				ui.close()
		"MATCH":
			if stage!=3: return
			advance(4,pick)
			page=index
			ui.open("LOG")
		"TRACK":
			selected=index
			ui.chart.place_pin(scene,Vector2.INF)
			ui.close()
		"STORY":
			selected=-2
			ui.chart.place_pin(scene,Vector2.INF)
			ui.close()
		"UNDO":
			scene.world.rewind_object(KEY+str(page))
			selected=-1
			ui.close()
		"INVENTORY":
			page=index
			ui.open("BAG")
		"SEEN":
			unread=false
			ui.queue_redraw()
		_:
			if key.begins_with("PAGE"):
				page=int(key.right(1))
				ui.queue_redraw()

func draw_page(ui,q: Vector2,w: float,sheet: String):
	if sheet=="DIALOG":
		if O.values.contrast: ui.draw_rect(Rect2(q+Vector2(18,113),Vector2(w-36,214)),Color("070b11"))
		G.text(ui,q+Vector2(36,148),contact_name(index)+"   ·   "+TITLES[index],w-72,23,G.GOLD)
		var line: String = INTRO[index] if stage==0 else ("Спасибо. "+objective if stage==4 else "Мы уже говорили. "+objective)
		ui.draw_multiline_string(ThemeDB.fallback_font,q+Vector2(36,222),line,HORIZONTAL_ALIGNMENT_LEFT,w-80,[19,23,28][O.values.subtitle],3,Color.WHITE if O.values.contrast else G.PEARL)
		if stage==0:
			for i in 2:
				ui.option("ACCEPT"+str(i),Rect2(q+Vector2(36,338+i*103),Vector2(w-72,89)),OPTIONS[index][i],i==0)
		else: ui.option("TRACK" if stage<4 else "STORY",Rect2(q+Vector2(36,355),Vector2(w-72,89)),"Показать цель")
		return
	for i in 4:
		var cell := (w-54)/4.
		ui.option("PAGE"+str(i),Rect2(q+Vector2(25+i*cell,100),Vector2(cell-7,86)),CITIES[i],i==page)
	var data := record(page)
	var phase := int(data.get("stage",0))
	var variant := int(data.get("pick",0))
	var lines := []
	var button := ""
	var label := ""
	if sheet=="BAG":
		if phase>=2:
			lines=[ITEMS[page]+("   ·   Проверено" if phase==4 else "   ·   Улика"),WHERE[page],NOTES[page][variant]]
			if phase==2 and page==index:
				button="READ"
				label="Изучить улику"
		else:
			lines=["В этом городе улик пока нет",WHERE[page],contact_name(page)+" подскажет, с чего начать."]
		if page==0 and scene.districts.signals:
			var list := []
			for i in 8:
				if scene.districts.signals&(1<<i): list.append(scene.districts.NAMES[i])
			lines.append("Записи Лики  ·  "+", ".join(list))
		if page==3 and int(scene.world.progress.get("noctis_imprint",0)) in [1,2]: lines.append("Оттиск  ·  Из Печатного двора")
	else:
		var text: String = objective if page==index else ("Завершено" if phase==4 else ("Начать разговор" if phase==0 else WHERE[page]))
		lines=[TITLES[page]+"    /    %d из 4"%phase, contact_name(page)+"   ·   "+WHERE[page], text]
		if page==index:
			lines.append("Сюжет   ·   "+primary)
			button="TRACK" if phase<4 else "STORY"
			label="Вести к поручению" if phase<4 else "К сюжету"
			if phase==2:
				button="INVENTORY"
				label="Открыть улику"
	var y := 225.
	for i in lines.size():
		var line: String = lines[i]
		ui.draw_multiline_string(ThemeDB.fallback_font,q+Vector2(32,y),line,HORIZONTAL_ALIGNMENT_LEFT,w-68,22 if i==0 else 19,2,G.GOLD if i==0 else G.PEARL)
		y+=64
	if button!="": ui.option(button,Rect2(q+Vector2(28,472),Vector2(271,87)),label,true)
	if phase>0 and ui.chart._history(scene.world,KEY+str(page)):
		ui.option("UNDO",Rect2(q+Vector2(317,472),Vector2(202,87)),"Откат улики")
	if sheet=="LOG" and page==index and phase<4: ui.option("STORY",Rect2(q+Vector2(536,472),Vector2(194,87)),"К сюжету")
	if unread: ui.option("SEEN",Rect2(q+Vector2(w-237,472),Vector2(206,87)),"Прочитано")
