extends Node
## A single scene-owned observer. No parallel transport clock or copies of
## streamed meshes. Public surface for the journal: snapshot, begin, answer.
signal changed
signal line_started(id: String, speaker: String, duration: float)
const Actor = preload("res://native/aurelia_walker.gd")
const E = preload("episodes.gd")
const L = preload("lines.gd")
const M = preload("memory.gd")
const Afterword = preload("afterword.gd")
const GALLERY := Vector3(8129,1,33.5)
const LANTERN := Vector3(12026,1,35)
const BRIDGE := Vector3(16000,1,88)
const PIT := Vector3(16200,1,-31)
var memory := M.new()
var game
var city
var book
var p
var cached := {}
var opened := {}
var confirm := -1
var hint := ""
var witness
var start_pose := Transform3D.IDENTITY
var fov := 0.
var pose_age := 0.
var lens: Camera3D
var turn := 0.
var was_speaking := false
var mode := ""
var tracking := true
var origin := Vector3.ZERO


func _ready():
	game = get_parent()
	city = game.districts
	p = game.player
	book = game.get_node("TouchControls").overlay.book
	memory.attach(game.world)
	game.world.history_step.connect(_history)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

func _history(action: StringName, item: Dictionary):
	if memory.data.is_empty() or memory.id()!="breach": return
	var key: String = item.get("object_id","")
	if not game.structure.nodes.has(key): return
	if action==&"record" and item.after.get("destroyed",false):
		memory.stamp("gap",key)
	elif action==&"object" and item.before.get("destroyed",true)==false:
		memory.stamp("restore",key)

func _goal(label: String, marker:=Vector3.INF):
	cached.goal = label
	cached.marker = marker

func _give(event: String, label: String, line: String="", who=null):
	cached.event = event
	cached.label = label
	cached.line = line if line!="" else event
	cached.actor = who

func _talk(i: int, event: String, label: String, line := ""):
	var actor = book.person(i)
	_goal(label,book.MEET[i])
	if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return
	var at: Vector3 = actor.global_position+Vector3.UP*1.34
	_goal(label,at)
	if book.accessible(at,3.15,actor): _give(event,label,line,actor)

func _near(at: Vector3, radius := 2.7) -> bool:
	return p.global_position.distance_to(at)<radius

func _observe():
	# Only sample transitions at the existing field navigator cadence. Clocks
	# below belong to the actual car, ferry and express.
	var id := memory.id()
	if id=="coach" and city.aurelia:
		var a = city.chapter
		if a.direction==a.exchange.RIDING and a.exchange.release<0.:
			var t: float = a.clock-a.exchange.arrival
			if t>=6. and t<30. and not memory.flag("on_air"):
				memory.stamp("on_air")
				a.set_rain(true,false)
				a.lighting(true,false)
	if city.xinhai:
		var port = city.canal.port(city)
		if id=="crossing" and port and port.aboard and port.index==1:
			if port.elapsed>port.DURATION*.48: memory.stamp("afloat")
		if id=="express" and city.line.aboard and city.line.elapsed>1.45:
			if not memory.flag("outage"):
				memory.stamp("outage")
				city.line.sky.select(1)
		if id=="shift" and city.line.grid in [1,2]:
			memory.stamp("actual_first",city.line.grid)

func refresh():
	var id := memory.id()
	cached = {"event":"","line":"","actor":null,"label":"","goal":"","marker":Vector3.INF,"timer":-1.}
	if memory.data.is_empty():
		_goal("Прослушай кассету у входа в экспедицию")
		if not game.replay and not city.active: _give("spool","Включить кассету")
		return
	_observe()
	var act := E.act(id)
	var here := clampi(city.district-7,0,3)
	if id=="free":
		_goal("Свободный мир · навести свидетелей")
		_talk(here,"visit","После рейса",Afterword.visit(memory,here))
		return
	if id=="answer":
		Afterword.goal(self,here)
		return
	if id=="credits":
		_give("credits","Титры")
		_goal("Заверши экспедицию")
		return
	if act!=here or (not city.active and act!=0):
		_goal("Через Атлас → "+E.ACTS[act])
		return
	match act:
		0: _morozov(id)
		1: _aurelia(id)
		2: _xinhai(id)
		3: _noctis(id)

func _morozov(id: String):
	if id=="breach":
		if not memory.flag("restore"):
			if not game.mission.completed and game.mission.stage<2:
				_goal("Подъезд → щит у западного тротуара. Отключи питание.",
					Vector3(0,1,-7) if game.mission.stage==0 else Vector3(-5,1,12))
			else:
				_goal("Верни пролом Откатом, глядя на обломки." if memory.flag("gap") else "Открой пролом у щита и примени к нему Откат.",Vector3(-5.1,1.4,1))
			return
		_goal("Сравни запись с тем, что слышал под обломками.")
		_give("breach","Сверить голоса")
		return
	if not city.active and game.mission.completed:
		_goal("Исследовать → Северный")
		return
	if id=="rooms":
		var room = p.interior_world
		var site: String = {"morozov/flat01":"flat","morozov/workshop":"work","morozov/shop":"shop"}.get(room.zone,"")
		if city.district!=0: _goal("Атлас → Северный")
		elif room.inside and site!="" and not memory.flag(site):
			_goal("Осмотри комнату. Следующее решение сохранит обе улики.")
			_give(site,{"flat":"Слушать кухню","work":"Осмотреть жетон","shop":"Перевернуть ленту"}[site])
		elif not memory.flag("flat"): _goal("Квартира 01 · открой дверь и послушай кухню.",Vector3(-15,1,-.5))
		elif not memory.flag("work"): _goal("Мастерская · сравни жетон с билетом.",Vector3(15,1,8.5))
		else:
			_goal("Чей билет пробит?")
			_give("rooms","Сопоставить улики")
	elif not game.mission.completed: _goal("Передай сигнал у маяка, затем открой Северный.",Vector3(0,1,19))
	elif id=="passenger":
		if city.district!=0: _goal("Атлас → Северный")
		else: _talk(0,id,"Спросить Семёна","familiar" if memory.pick("spool")==0 else id)
	else:
		# Three independent places give the reference, repetition and echo.
		# The remaining channels can also be read in person in any order.
		var second := 1 if memory.pick("rooms")==1 else 5
		for station in [0,second,3]:
			if (city.signals & (1<<station))==0:
				_goal("Сними частоту · "+city.NAMES[station],city.relay(station)+Vector3.UP)
				return
		var port: Vector3 = city.relay(3)+Vector3.UP
		_goal("Речной порт · сведи наложенные каналы у причала.",port)
		if _near(port,3.7): _give("receiver","Настроить приёмник")

func _aurelia(id: String):
	var a = city.chapter
	if id=="reader":
		_talk(1,id,"Найти Веру на Бирже","named" if memory.pick("passenger")==0 else id)
	elif id=="coach":
		_goal("Биржа · поднимись в монорельс и жди объявления.",a.HUB+a.exchange.ENTRY)
		var t: float = a.clock-a.exchange.arrival
		if a.direction==a.exchange.RIDING and t>=6. and t<30. and a.exchange.release<0.:
			var easy: bool = memory.data.relaxed
			if t<17. or easy:
				cached.timer = -1. if easy else 17.-t
				_give("coach","Ответить в вагоне")
			else: _give("late","Разобрать эхо")
		elif memory.flag("on_air") and a.direction==0: _give("late","Запись диспетчера")
	elif id=="catalogue":
		var v = a.nearby_venue()
		if memory.pick("reader")==1 and not memory.flag("model"):
			var plate := 2 if memory.data.paths.knock else 3
			var model = a.nearby_gallery()
			_goal("Галерея у Биржи · выбери на макете "+a.NAMES[plate]+".",GALLERY)
			if model and model.exhibit==plate: _give("model","Открыть корешок")
			return
		var expected := 4 if memory.pick("reader")==0 else 5
		_goal("Биржа · свет в зале и запись №%d на пульте."%(expected+1),Vector3(7971,1,31.5))
		if v and v.district==0 and not v.lit:
			_goal("Зажги свет у входа в читальный зал.",v.to_global(v.switch_position))
		if v and v.control(p.position)==1 and v.lit:
			if v.district==1 and not memory.flag("coffee"): _give("coffee","Взять чек")
			if v.district==0:
				_goal("Каталог · запись %d/%d, нужна №%d."%[v.mode+1,v.MODES[0],expected+1],v.to_global(v.CONSOLE))
				if v.mode==expected: _give(id,"Сверить корешок")
	elif id=="archive":
		if a.stage==3:
			var sent: bool = a.ending=="send"
			_goal("Прослушай ответ Архива и найди Цзюня на канале.")
			_give("sent" if sent else "sealed","Ответ Архива")
		elif a.stage==0: _goal("Прими сигнал Биржи.",city.relay(8)+Vector3.UP)
		elif p.position.y<30.: _goal("На лифте к крыше Архива.",a.HUB+a.LIFT)
		else:
			_goal("Переход на высоте 48 м → терминал.",a.HUB+a.ARCHIVE)
			if a.stage==2 and a.at(a.ARCHIVE): _give("archive","Открыть эфир")

func _xinhai(id: String):
	var port = city.canal.port(city)
	var rail = city.line
	if id=="lantern":
		if not port or port.index!=1 or (memory.pick("archive")==1 and not port.powered):
			_goal("Закрытый эфир · включи свет павильона у канала.",LANTERN)
			return
		_talk(2,"lantern","Спросить Цзюня","silent" if memory.pick("archive")==1 else "lantern")
	elif id=="crossing":
		var at := Vector3(12026,1,12)
		if port and port.index==1: at = port.to_global(Vector3(0,.81,12.*port.from_side))
		_goal("Переправься на пароме у павильона. Прислушайся к воде.",at)
		if port and port.index==1 and port.aboard and not memory.flag("water"):
			_give("water","Слушать воду")
		elif memory.flag("afloat") and not city.canal.riding:
			_goal("Реши, кому оставить место у воды.")
			_give("crossing","Ответить с берега")
	elif id=="express":
		if city.canal.step<3:
			_goal("Сверь путь парома · "+city.canal.STATIONS[city.canal.step],city.canal.target())
		else:
			_goal("Сядь в экспресс. Выбери, где вернуть свет.",Vector3(12011.4,1,32))
			if memory.flag("outage"): _give("express","Распределить свет")
	elif id=="shift":
		var first: int = memory.data.paths.first
		var grid: int = rail.grid
		var required := first if grid==0 else (3^grid)
		var actual := int(memory.data.flags.get("actual_first",first))
		if actual!=first and not memory.flag("lost"):
			_goal("Уточни, на каком берегу остались люди.")
			_give("lost","Ответить Цзюню")
			return
		var need := first if actual==first else 3
		var missing: int = need & ~rail.machines
		if not memory.flag("rescue") and (grid & missing)!=0:
			var north := (grid & missing & 1)!=0
			var machine := Vector3(12024,1,-300. if north else 300.)
			_goal("Запусти полив в Садах." if north else "Освободи тельфер Верфи.",machine)
			return
		if not memory.flag("rescue") and missing==0:
			_goal("Узнай, кто вышел к свету.")
			_give("rescue","Проверить перекличку","garden" if first==1 else "yard")
			return
		if grid<3:
			var z := -300. if required==1 else 300.
			var local := absf(p.position.z-z)<78.
			var origin_z := -300. if p.position.z < -160. else (300. if p.position.z>160. else 32.)
			var side := 12004.6 if required==1 else 12011.4
			if origin_z!=32.: side = 12004.6
			_goal("Подстанция · "+("Сады" if required==1 else "Верфь"),
				Vector3(11980,1,z) if local else Vector3(side,1,origin_z))
		elif grid==3:
			_goal("Обе линии горят. Передай сигнал в узле Канал.",Vector3(12008,1,32))
		else:
			_goal("Реши, кого записать в ведомость.")
			_give("shift","Закрыть ведомость")

func _noctis(id: String):
	var night = city.night_city
	var street = night.streets
	var tower = night.tower
	if id=="press":
		if street.bits!=7:
			for j in 3:
				if (street.bits & (1<<j))==0:
					if j>night.progress or (j!=night.court and p.position.z<45.):
						var gate: Vector3 = night.BACK if night.court>j else night._goal()
						_goal("Открой путь к мастерской · "+street.ROOMS[j],night.HUB+Vector3.RIGHT*(100*night.court)+gate+Vector3.UP)
					else: _goal("Свяжи мастерские · "+street.JOBS[j],BRIDGE+Vector3.RIGHT*(100*j))
					return
		if street.delivery<3:
			_goal("Оттиск идёт против хода часов · "+street.TASKS[street.delivery],BRIDGE+Vector3.RIGHT*(100*(2-street.delivery)))
		else: _talk(3,"press","Разобрать оттиск")
	elif id in ["mirror","peal"]:
		if night.court==0:
			var sealed: bool = night.progress==0
			_goal("Через печать в Звонницу.",night.HUB+(night.SEALS[0] if sealed else night.EXIT)+Vector3.UP)
			return
		if not tower or night.court!=1:
			_goal("Вернись во двор Звонницы.",night.HUB+Vector3.RIGHT*200+night.BACK+Vector3.UP)
			return
		if p.position.y<23.:
			_goal("Поднимись на лифте колокольни.",tower.to_global(tower.LAND+Vector3.UP))
		elif id=="mirror":
			var past: bool = tower.bits&1!=0
			_goal("Посмотри инверсию в Архиве, дважды настрой купол.",tower.to_global(tower.DOME if past else tower.ARCHIVE))
			if tower.bits&3==3: _give("mirror","Сопоставить прошлое")
		elif _near(tower.to_global(tower.ARCHIVE),3.) and not memory.flag("letter"):
			_goal("Архив · прочти письмо отца или вернись к колоколу.",tower.to_global(tower.BELL))
			_give("letter","Письмо отца")
		elif not tower.bits&4: _goal("Ударь в колокол.",tower.to_global(tower.BELL))
		else:
			var proof := memory.pick("press")==1
			_goal("Читай оттиск справа." if proof else "Читай с лицевой стороны.",tower.to_global(tower.BELL))
			if _near(tower.to_global(tower.BELL),3.): _give("peal","Ответить звоном","peal" if proof else "front")
	elif id=="rift":
		if night.court==1 and p.position.y>23.:
			_goal("Спустись к печатям.",tower.to_global(tower.LAND+Vector3.UP*tower.UP))
		elif night.court!=2 or night.progress<3:
			_goal("Через нижние печати к Разлому.",night.HUB+Vector3.RIGHT*(night.court*100)+night._goal()+Vector3.UP)
		else:
			_goal("У края Разлома выбери исход.",PIT)
			if _near(PIT): _give("rift","Решить судьбу рейса")

func snapshot(locale := "ru") -> Dictionary:
	refresh()
	var id := memory.id()
	var at: Vector3 = cached.marker
	var live: Dictionary = memory.data
	var key: String = opened.get("line",cached.line)
	return {"episode":id,"act":E.act(id)+1,"title":E.TITLES[id],"required":[cached.goal],
		"optional":[E.OPTIONAL[E.act(id)]],"clues":live.get("flags",{}).duplicate(true),
		"choices":live.get("choices",{}).duplicate(true),"relationships":live.get("trust",{}).duplicate(),
		"paths":live.get("paths",{}).duplicate(),"notice":live.get("notice",""),"ending":memory.ending(),
		"markers":[{"world":at,"caption":cached.goal}] if at.is_finite() else [],
		"offer":cached.event,"seconds":cached.timer,"speaker":L.LINES[key][0] if key!="" else "",
		"line_id":key,"subtitle":L.text(key,locale) if key!="" else "",
		"answers":answers(),"history":live.get("log",[]).duplicate(true)}

func answers() -> Array:
	var event: String = opened.get("event","")
	if event=="visit" or event=="replay": return ["Закрыть"]
	var options: Array = E.CHOICES.get(event,[]).duplicate()
	if event=="rift" and not memory.harmony(): options.resize(2)
	if event=="lantern" and memory.pick("archive")==1: options[0]="Передать стук"
	return options

func begin(event: String, replay_key := "") -> bool:
	if not opened.is_empty() or game.leaving: return false
	refresh()
	if event=="replay":
		if replay_key not in L.LINES: return false
		var known := false
		for entry in memory.data.get("log",[]):
			if entry.line==replay_key: known = true
		if not known: return false
		opened = {"event":"replay","line":replay_key,"actor":null}
	elif event=="spool" and memory.data.is_empty():
		opened = {"event":"spool","line":"spool","actor":null}
	elif event!="" and cached.event==event:
		opened = cached.duplicate()
	else: return false
	hint = ""
	confirm = -1
	origin = p.global_position
	witness = opened.actor
	if is_instance_valid(witness): start_pose = witness.transform
	if witness is Actor:
		turn = witness.looking
		was_speaking = witness.speaking
		witness.speaking = true
	lens = get_viewport().get_camera_3d()
	if not lens: lens = p.camera
	fov = lens.fov
	pose_age = 0.
	mode = memory.id()
	set_process(true)
	var key: String = opened.line
	line_started.emit(key,L.LINES[key][0],L.duration(key))
	return true

func _process(dt: float):
	if opened.is_empty(): return
	if not is_instance_valid(lens) or not is_instance_valid(p) or game.leaving or origin.distance_squared_to(p.global_position)>4.:
		book.interrupt()
		return
	if not get_tree().paused: return
	pose_age += dt
	var u := smoothstep(0.,.5,pose_age)
	var ease := u*(1.-smoothstep(1.8,2.4,pose_age))
	lens.fov = fov-3.6*ease
	if is_instance_valid(witness) and witness.is_inside_tree() and witness is Actor:
		var offset: Vector3 = witness.to_local(p.global_position)
		var yaw := clampf(atan2(-offset.x,-offset.z),-.72,.72)
		witness.looking = yaw*u
		if not witness.seated:
			witness.transform = start_pose*Transform3D(Basis(Vector3.UP,yaw*.45*u),Vector3.ZERO)
		witness._apply(minf(dt,.05))

func cancel():
	if opened.is_empty(): return
	if is_instance_valid(lens): lens.fov = fov
	if is_instance_valid(witness):
		witness.transform = start_pose
		if witness is Actor:
			witness.looking = turn
			witness.speaking = was_speaking
	witness = null
	opened.clear()
	confirm = -1
	set_process(false)

func _exit_tree():
	cancel()

func _effect(id: String, choice: int):
	match id:
		"spool":
			if not city.active: game.get_node("Weather").set_weather(2)
		"passenger": game.get_node("Weather").set_weather(0 if choice==0 else 1)
		"receiver": city.signals = game.world.progress.relays
		"coach","late":
			city.chapter.set_rain(id=="late" or choice==0)
		"lantern": city.line.sky.select(3 if choice==0 else 1)
		"crossing": city.line.sky.select(2 if choice==0 else 3)
		"express": city.line.sky.select(3 if choice==1 else 1)
		"shift": city.line.sky.select(0 if choice==1 else 1)
		"press": game.get_node("Climate").noctis_mode = 2 if choice==0 else 1
		"peal":
			if city.night_city.tower: city.night_city.tower._strike()
		"rift":
			var air = game.get_node("Climate")
			air.noctis_mode = [2,1,0][choice]
			air._process(0.)
			game.world.save_world()

func answer(number: int, accept := false) -> bool:
	if opened.is_empty() or mode!=memory.id() or number<0 or number>=answers().size(): return false
	var event: String = opened.event
	if event in ["replay","visit"]:
		cancel()
		return true
	if event!="spool":
		refresh()
		if event!=cached.event:
			hint = "Сцена изменилась. Вернись к свидетелю."
			return false
	if event=="receiver" and number==0:
		hint = "Шумы в семи записях совпали. Это один состав."
		return false
	if E.CHOICES[event].size()>1 and event!="peal":
		if not accept or confirm!=number:
			confirm = number
			hint = "Решение останется в памяти после Отката."
			return false
		if not memory.checkpoint(event,number):
			hint = memory.error
			return false
	var line: String = opened.line
	if event=="archive":
		if not city.chapter.use(number==1) or city.chapter.stage!=3:
			hint = "Вернись к пульту Архива."
			return false
	if event in ["sent","sealed"]:
		number = int(event=="sealed")
		event = "archive"
	if event=="rift" and city.night_city.progress<4:
		if not city.night_city.use(p) or city.night_city.progress!=4:
			hint = "Вернись к границе Разлома."
			return false
	# Include the five channels decoded at the port in the same disk write.
	var old_relays = game.world.progress.get("relays",0)
	if event=="receiver": game.world.progress.relays = 255
	if not memory.decide(event,number,line):
		if event=="receiver": game.world.progress.relays = old_relays
		hint = memory.error
		return false
	_effect(event,number)
	cancel()
	changed.emit()
	return true
