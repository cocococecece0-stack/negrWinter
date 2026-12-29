extends RefCounted
## Only confirmed memories live in progress. Never copy or replace the sector
## baseline, the physical history stack, passenger manifests or legacy endings.
const E = preload("episodes.gd")
const KEY := "return_ticket_v1"
const ENDINGS := ["depart","stay","chorus"]
var data := {}
var world
var error := ""

func attach(host):
	world = host
	var raw = world.progress.get(KEY)
	if raw==null: return
	if not raw is Dictionary or not raw.get("episode","") in E.ORDER+["free"]:
		error = "Неизвестная версия истории. Исходный слот сохранён."
		return
	for field in ["flags","choices","trust","paths","checkpoint"]:
		if not raw.get(field) is Dictionary:
			error = "Не удалось прочесть историю. Выберите другой слот."
			return
	data = raw

func id() -> String:
	return data.get("episode","spool")

func flag(key: String) -> bool:
	return data.get("flags",{}).has(key)

func pick(key: String, fallback := -1) -> int:
	return int(data.get("choices",{}).get(key,fallback))

func trust(key: String) -> int:
	return int(data.get("trust",{}).get(key,0))

func ending() -> String:
	return ENDINGS[pick("rift")] if pick("rift") in [0,1,2] else ""

func harmony() -> bool:
	return flag("water") and pick("shift")==1 and trust("jun")>0 and trust("vera")>0 and flag("flat")

func write(next: Dictionary) -> bool:
	world.progress[KEY] = next
	if not world.save_world():
		if data.is_empty(): world.progress.erase(KEY)
		else: world.progress[KEY] = data
		error = "Ошибка записи. Повторите действие."
		return false
	data = next
	error = ""
	return true

func checkpoint(key: String, number: int) -> bool:
	if data.is_empty(): return true
	var next := data.duplicate(true)
	next.checkpoint = {"episode":id(),"choice":number,"event":key,"facts":data.flags.duplicate(),
		"paths":data.paths.duplicate(),"answers":data.choices.duplicate(),"trust":data.trust.duplicate()}
	return write(next)

func stamp(key: String, value=true) -> bool:
	if data.is_empty() or flag(key): return false
	var next := data.duplicate(true)
	next.flags[key] = value
	return write(next)

func _bond(next: Dictionary, person: String, amount: int):
	next.trust[person] = int(next.trust.get(person,0))+amount

func decide(event: String, choice: int, line: String) -> bool:
	if event not in E.CHOICES or choice<0 or choice>=E.CHOICES[event].size(): return false
	if data.is_empty() and (event!="spool" or not error.is_empty()): return false
	var next := data.duplicate(true)
	if data.is_empty():
		next = {"episode":"spool","flags":{},"choices":{},"trust":{},"paths":{},"checkpoint":{},
			"sequence":0,"log":[],"act":0,"relaxed":false,"notice":"","phase":"","scene":""}
	var episode := id()
	if event!=episode and event not in ["flat","work","shop","coffee","water","letter","late","sent","sealed"]+ENDINGS: return false
	if event=="rift" and choice==2 and not harmony(): return false
	if event in ENDINGS and event!=ending(): return false
	if event!="peal" and next.choices.has(event): return false
	next.scene = line
	next.phase = "after"
	next.notice = ""
	var advance := true
	match event:
		"flat","work","shop","coffee","water","letter":
			next.flags[event] = true
			next.notice = {"flat":"В кухне дважды звякнула ложка.","work":"На жетоне нет следов компостера.",
				"shop":"У отца был второй экземпляр.","coffee":"Касса уже печатала 22:38.",
				"water":"Орра ответила на низкой частоте.","letter":"Отец тоже был пассажиром."}[event]
			advance = false
		"spool":
			_bond(next,"semyon",int(choice==0))
			next.notice = "Откат возвращает вещи. Люди помнят твои слова."
		"breach":
			next.flags["echo"] = true
			next.notice = "Под обвалом звучал голос Курьера."
		"rooms":
			next.flags["version"] = choice
			next.notice = "Семён проверит твою версию по списку."
		"passenger":
			_bond(next,"semyon",1 if choice==0 else -1)
			next.paths["signed"] = choice==0
			next.notice = "Вера увидит имя Лики." if choice==0 else "У кассы останется пустая строка."
		"receiver":
			if choice!=1: return false
			next.paths["train"] = true
			next.notice = "Семь наложений разошлись. На билете проступила Биржа."
		"reader":
			_bond(next,"vera",2 if choice==0 else -1)
			next.paths["private"] = choice==0
			next.notice = "Вера даёт ключ от закрытой записи." if choice==0 else "Открытый каталог виден всей Бирже."
		"late","coach":
			next.paths["knock"] = event=="coach" and choice==1
			next.notice = "По вагонам передали два стука." if next.paths.knock else "На платформе слышали голос Курьера."
		"catalogue":
			next.flags["copy"] = choice
			_bond(next,"vera",int(choice==1))
		"archive":
			next.paths["public"] = choice==0
			_bond(next,"vera",-1 if choice==0 and pick("reader")==0 else 1)
			next.notice = "Башни передают голос и подпись." if choice==0 else "Лента у Лики. Канал останется без объявления."
		"sent","sealed":
			next.flags["receipt"] = true
			advance = false
		"lantern":
			next.paths["signal"] = choice==0
			_bond(next,"jun",1 if choice==1 else 0)
			next.notice = "Цзюнь зовёт смену к воде." if choice==0 else "Рулевой видит путь по фонарям."
		"crossing":
			next.paths["escort"] = choice==0
			_bond(next,"jun",1 if choice==0 else -1)
		"express":
			next.paths["first"] = 1 if choice==0 else 2
			next.notice = "Сначала восстанови свет в Садах." if choice==0 else "Первым ждёт тельфер Верфи."
		"shift":
			next.paths["crew"] = choice==1
			_bond(next,"jun",1 if choice==1 else -1)
			next.notice = "В ведомости осталась Лика." if choice==0 else "Лика осталась держать дверь для смены."
		"press":
			next.paths["proof"] = choice==1
			_bond(next,"ruta",1 if choice==1 else -1)
		"mirror":
			next.flags["father"] = true
		"peal":
			var beat := int(next.sequence)
			if choice!=2-beat:
				next.sequence = 0
				next.notice = "Ответа нет. Читай оттиск с правого края."
				return write(next)
			next.sequence = beat+1
			next.notice = ["Пресс. Слышен скрип пружины.","Часы. Остался свет.","На пустой удар отозвался Разлом."][beat]
			if beat<2: return write(next)
			next.paths["answer"] = true
		"rift":
			next.paths["ending"] = ENDINGS[choice]
			next.notice = ["Утренний рейс ушёл.","Последние семь минут повторяются.","Орра услышала шесть голосов."][choice]
		"depart","stay","chorus":
			next.flags["epilogue"] = true
			advance = false
		"answer":
			next.notice = "Ответ передан. Имена останутся в журнале."
		"credits":
			next.notice = "Города открыты. Свидетелей можно навестить."
	next.choices[event] = choice
	next.log.append({"scene":episode,"line":line,"choice":choice})
	if advance:
		next.episode = E.next(episode)
		next.act = E.act(next.episode)
	return write(next)
