extends RefCounted
## Only confirmed memories live in progress. Never copy or replace the sector
## baseline, the physical history stack, passenger manifests or legacy endings.
const E = preload("episodes.gd")
const Resolution=preload("resolution.gd")
const KEY := "return_ticket_v1"
const ENDINGS := ["depart","stay","chorus"]
var data := {}
var world
var error := ""
var locked := false
const SIDE := {"breach":["under"],"passenger":["window"],"rooms":["flat","work","shop"],"coach":["late","listen"],"catalogue":["coffee","model","compare"],
	"crossing":["water","beacon","signal"],"shift":["rescue","lost"],"press":["walk","ink"],"rift":["walk","water","amend","count"],"peal":["letter"],"answer":["depart","stay","chorus","knock_back"]}

static func integer(value, lo: int, hi: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=lo and value<=hi and floor(value)==value

# PR102 has no schema member. JSON round trips integers as floats.
static func valid(raw) -> bool:
	if not raw is Dictionary or not integer(raw.get("schema",1),1,1): return false
	if raw.get("episode") not in E.ORDER+["free"]: return false
	for field in ["flags","choices","trust","paths","checkpoint"]:
		if not raw.get(field) is Dictionary: return false
	if not raw.get("log") is Array or not raw.get("relaxed") is bool: return false
	if not integer(raw.get("sequence"),0,3) or not integer(raw.get("act"),0,3): return false
	if not raw.get("notice","") is String or not raw.get("scene","") is String: return false
	for name in raw.trust:
		if not integer(raw.trust[name],-32,32): return false
	for name in raw.choices:
		if not E.CHOICES.has(name) or not integer(raw.choices[name],0,E.CHOICES[name].size()-1): return false
	if raw.paths.has("finale_id"):
		if not raw.paths.finale_id is String or raw.episode not in ["credits","free"]: return false
		if raw.paths.finale_id!=Resolution.choose(raw): return false
	var required := E.ORDER.size() if raw.episode=="free" else E.ORDER.find(raw.episode)
	for i in E.ORDER.size():
		var done: bool = raw.choices.has(E.ORDER[i]) or (i==6 and raw.choices.has("late"))
		if done!=(i<required): return false
	if raw.choices.has("late") and raw.choices.has("coach"): return false
	if raw.episode=="peal" and raw.sequence>2: return false
	if raw.choices.has("express") and (not integer(raw.paths.get("first"),1,2) or raw.paths.first!=1+raw.choices.express): return false
	if raw.choices.has("rift"):
		var end: String = ENDINGS[int(raw.choices.rift)]
		if (not raw.paths.get("ending") is String or raw.paths.ending!=end) or (raw.flags.has("epilogue")!=raw.choices.has(end)): return false
	if raw.choices.has("breach") and (not raw.flags.has("echo")): return false
	if raw.flags.has("arrival") and not integer(raw.flags.arrival,1,2): return false
	if raw.flags.has("actual_first") and not integer(raw.flags.actual_first,1,2): return false
	for name in ["gap","restore"]:
		if raw.flags.has(name) and not raw.flags[name] is String: return false
	if raw.flags.has("afloat") and not raw.flags.afloat is bool and not integer(raw.flags.afloat,-1,1): return false
	if raw.choices.has("reader") and raw.episode=="catalogue" and not raw.paths.get("knock") is bool: return false
	for key in ["epilogue","under","window","listen","compare","beacon","signal","ink","water","walk","flat","work","letter","rescue","lost"]:
		if raw.flags.has(key) and (not raw.flags[key] is bool or not raw.flags[key]): return false
	if raw.choices.has("rift") and raw.choices.rift==2:
		if not (raw.flags.has("water") or raw.flags.has("walk")) or raw.choices.get("shift")!=1 or not raw.flags.has("flat"): return false
		if raw.trust.get("jun",0)<=0 or raw.trust.get("vera",0)<=0: return false
	if raw.log.size()!=raw.choices.size(): return false
	var seen := {}
	var position := 0
	for entry in raw.log:
		if not entry is Dictionary or entry.get("scene") not in E.ORDER: return false
		if entry.get("line") not in preload("lines.gd").LINES or not entry.get("event","") is String: return false
		if not integer(entry.get("choice"),0,2): return false
		if position>=E.ORDER.size() or entry.scene!=E.ORDER[position]: return false
		var event: String = entry.get("event",entry.line)
		if not entry.has("event"):
			# In the original journal voices and stage IDs were separate.
			event = {"familiar":"passenger","named":"reader","silent":"lantern","sent":"archive",
				"sealed":"archive","garden":"rescue","yard":"rescue","front":"peal",
				"goodbye":"answer","again":"answer"}.get(entry.line,entry.line)
		if not raw.choices.has(event) or raw.choices[event]!=entry.choice or seen.has(event): return false
		if event==entry.scene or event=="late" and entry.scene=="coach": position+=1
		elif event not in SIDE.get(entry.scene,[]): return false
		seen[event] = true
	return position==required

func attach(host):
	world = host
	locked = world.has_meta("ticket_read_only")
	if locked:
		error = "Слот повреждён или новее игры. Запись отключена. Выберите другой слот."
		return
	if not world.progress.has(KEY): return
	var raw = world.progress[KEY]
	if not valid(raw):
		locked = true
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
	return (flag("water") or flag("walk")) and pick("shift")==1 and trust("jun")>0 and trust("vera")>0 and flag("flat")

func write(next: Dictionary) -> bool:
	if locked: return false
	next.schema = 1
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
	if locked or line not in preload("lines.gd").LINES or event not in E.CHOICES or choice<0 or choice>=E.CHOICES[event].size(): return false
	if data.is_empty() and (event!="spool" or locked): return false
	var next := data.duplicate(true)
	if data.is_empty():
		next = {"episode":"spool","flags":{},"choices":{},"trust":{},"paths":{},"checkpoint":{},
			"sequence":0,"log":[],"act":0,"relaxed":false,"notice":"","phase":"","scene":""}
	var episode := id()
	if event!=episode and event not in SIDE.get(episode,[]): return false
	if event=="rift" and choice==2 and not harmony(): return false
	if event in ENDINGS and event!=ending(): return false
	if event=="knock_back" and (ending()!="depart" or not flag("epilogue")): return false
	if event=="answer" and (not flag("epilogue") or (ending()=="depart" and not flag("knock_back"))): return false
	if event!="peal" and next.choices.has(event): return false
	# Capture the state before a decision in the *same* world write.
	if E.CHOICES[event].size()>1 and event!="peal":
		next.checkpoint = {"episode":episode,"choice":choice,"event":event,"facts":next.flags.duplicate(),
			"paths":next.paths.duplicate(),"answers":next.choices.duplicate(),"trust":next.trust.duplicate()}
	next.scene = line
	next.phase = "after"
	next.notice = ""
	var advance := true
	match event:
		"beacon","signal","ink","amend","count":
			advance = false
			if event=="signal" and (not flag("beacon") or choice!=pick("lantern")): return false
			next.flags[event] = true
			if event=="amend": _bond(next,"vera",1-trust("vera"))
			if event=="count": _bond(next,"jun",1-trust("jun"))
			next.notice = {"beacon":"Два коротких огня." if pick("lantern")==1 else "Один долгий огонь.",
				"signal":"На сходнях повторили твой знак.","ink":"Часы в центре. С лицевой стороны первым горит фонарь.",
				"amend":"Вера доверила тебе копию. Старую подпись она помнит.",
				"count":"Цзюнь отдал свою половину списка."}[event]
		"under","window","listen","compare":
			if event=="compare" and choice!=1: return false
			advance = false
			next.flags[event] = true
			next.notice = {"under":"Под плитой · «Вагон пустой». Теперь верни этот пролом.",
				"window":"Место 7 занято. Семён ехал стоя.",
				"listen":"У платформы звали войти. В пути — выйти.",
				"compare":"Штамп поставили до имени. У седьмого места две карточки."}[event]
		"flat","work","shop","coffee","water","letter":
			next.flags[event] = true
			next.notice = {"flat":"В кухне дважды звякнула ложка.","work":"На жетоне нет следов компостера.",
				"shop":"У отца был второй экземпляр.","coffee":"Касса уже печатала 22:38.",
				"water":"Орра ответила на низкой частоте.","letter":"Отец тоже был пассажиром."}[event]
			advance = false
		"walk":
			advance = false
			next.flags.walk = true
			next.notice = "Под мостом слышен тот же низкий ответ Орры."
			_bond(next,"ruta",1)
		"model","rescue","lost":
			advance = false
			next.flags[event] = true
			next.notice = {"model":"Открыт корешок №6 в читальном зале.","rescue":"Пассажиры вышли к свету.",
				"lost":"Понадобятся и тельфер, и полив."}[event]
			if event=="lost": _bond(next,"jun",-1)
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
			_bond(next,"semyon",[1,-1,0][choice])
			next.paths["signed"] = choice==0
			next.notice = ["Вера узнает Лику. Семён вычеркнут.","Билет у Семёна. Лика осталась у двери.","Семён не заполнил строку. Остались два прокола."][choice]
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
			next.paths["kept_word"] = not flag("lost")
			_bond(next,"jun",1 if choice==1 else -1)
			next.notice = "В ведомости осталась Лика." if choice==0 else "Лика осталась держать дверь для смены."
		"press":
			next.paths["proof"] = choice==1
			_bond(next,"ruta",1 if choice==1 else -1)
		"mirror":
			next.flags["father"] = true
		"peal":
			var beat := int(next.sequence)
			var forward := pick("press")==0
			if choice!=(beat if forward else 2-beat):
				next.sequence = 0
				next.notice = "Начни от фонаря." if forward else "Начни от пресса."
				return write(next)
			next.sequence = beat+1
			next.notice = ["Зажёгся фонарь." if forward else "Скрипнула пружина пресса.","Часы пошли.","На пустой удар отозвался Разлом."][beat]
			if beat<2: return write(next)
			next.paths["answer"] = true
		"rift":
			next.paths["ending"] = ENDINGS[choice]
			next.notice = ["Утренний рейс ушёл.","Последние семь минут повторяются.","Орра услышала шесть голосов."][choice]
		"depart","stay","chorus":
			next.flags["epilogue"] = true
			next.notice = {"depart":"Биржа · последний поезд.","stay":"Северный · зажги свет дома.","chorus":"Ответь с крыши Звонницы."}[event]
			advance = false
		"knock_back":
			next.flags.knock_back = true
			next.notice = "Один стук. Лика ждёт второго."
			advance = false
		"answer":
			next.paths["finale_id"]=Resolution.choose(next)
			next.notice = Resolution.TITLES[next.paths.finale_id]+" · Ответ передан."
		"credits":
			next.notice = Resolution.reaction(next,false)
	next.choices[event] = choice
	next.log.append({"event":event,"scene":episode,"line":line,"choice":choice})
	if advance:
		next.episode = E.next(episode)
		next.act = E.act(next.episode)
	return write(next)
