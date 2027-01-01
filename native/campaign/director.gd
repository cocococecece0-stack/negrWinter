extends Node
## A single scene-owned observer. No parallel transport clock or copies of
## streamed meshes. Public surface for the journal: snapshot, begin, answer.
signal changed
signal line_started(id: String, speaker: String, duration: float)
const Actor = preload("res://native/aurelia_walker.gd")
const E = preload("episodes.gd")
const L = preload("lines.gd")
const M = preload("memory.gd")
const Resolution=preload("resolution.gd")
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
var before_commit := 0.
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
var shot := Basis.IDENTITY
var focus := Basis.IDENTITY
var cues := preload("cues.gd").new()
var companion
var linger := 0.
var previous_speaker
var press_id := -1
var press_start := Vector2.ZERO

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		press_id=-1

var gallery = preload("tableau.gd").new()
var aisle = preload("aisle.gd").new()
var escort := preload("escort.gd").new()


func _ready():
	game = get_parent()
	add_child(cues)
	city = game.districts
	p = game.player
	book = game.get_node("TouchControls").overlay.book
	memory.attach(game.world)
	add_child(aisle)
	add_child(gallery)
	game.world.history_step.connect(_history)
	set_process_input(memory.id() in ["archive","rift"])
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

# Intercept only the two original irreversible terminal actions, while
# their matching story scene is live. Keep USE and REWIND elsewhere intact.
func _input(event):
	if p.flight.enabled or not opened.is_empty() or get_tree().paused or game.transit.opened:
		press_id=-1
		return
	if event is InputEventScreenDrag and event.index==press_id:
		if press_start.distance_to(event.position)>20.: press_id=-1
		get_viewport().set_input_as_handled()
		return
	var episode := memory.id()
	if episode not in ["archive","rift"]: return
	if episode=="archive" and (not city.aurelia or city.chapter.stage!=2 or not city.chapter.at(city.chapter.ARCHIVE)): return
	if episode=="rift" and (not city.night_city or city.night_city.progress!=3 or not _near(PIT,2.6)): return
	var ui = game.get_node("TouchControls").overlay
	if event is InputEventKey:
		if not event.pressed or event.echo or (event.keycode!=KEY_E and (episode!="archive" or event.keycode!=KEY_R)): return
	elif event is InputEventScreenTouch and ui.controller.enabled:
		if not event.pressed or event.canceled:
			if event.index!=press_id: return
			press_id=-1
			get_viewport().set_input_as_handled()
			if event.canceled or press_start.distance_to(event.position)>20.: return
		var buttons := ["USE","REWIND"] if episode=="archive" else ["USE"]
		var hit := false
		for key in buttons:
			if event.position.distance_to(ui.size*ui.controller.ACTIONS[key])<=ui.diameter(key)*.5: hit = true
		if not hit: return
		if event.pressed:
			if press_id<0 or press_id==event.index:
				press_id=event.index
				press_start=event.position
			get_viewport().set_input_as_handled()
			return
	else: return
	refresh()
	if cached.event==episode:
		tracking=true
		ui.extra()
		get_viewport().set_input_as_handled()

func _history(action: StringName, item: Dictionary):
	if memory.data.is_empty() or memory.id()!="breach": return
	if action in [&"sector",&"restore"] and memory.flag("under"):
		# The interaction still checks the actual intact panel after the rewind.
		memory.data.flags.restore = "morozov/north/demo/floor_00/section_00"
		return
	var key: String = item.get("object_id","")
	if key!="morozov/north/demo/floor_00/section_00": return
	# WorldState is already committing this transaction. Attach knowledge
	# to its payload without making a second save from a history observer.
	var facts: Dictionary = memory.data.flags
	if action==&"record" and item.after.get("destroyed",false):
		facts.gap = key
		facts.erase("restore")
	elif action==&"object" and item.after.get("destroyed",false) and not item.before.get("destroyed",true):
		facts.gap = key
		facts.restore = key

func _goal(label: String, marker:=Vector3.INF):
	cached.goal = label
	cached.marker = marker

func _give(event: String, label: String, line: String="", who=null):
	# Keep the objective and marker, but never arm a ground interaction in flight.
	if p.flight.enabled: return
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
	var retry: bool=is_instance_valid(previous_speaker) and actor==previous_speaker and linger>Time.get_ticks_msec()
	if book.accessible(at,4.15 if retry else 3.15,actor): _give(event,label,line,actor)

func _near(at: Vector3, radius := 2.7) -> bool:
	return p.global_position.distance_to(at)<radius

func facing(at: Vector3) -> bool:
	var view := get_viewport().get_camera_3d()
	if view==null: view=p.camera
	return -view.global_basis.z.dot((at-view.global_position).normalized())>.83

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
			if not is_instance_valid(companion) or companion.landed or companion.get_parent()!=port:
				if is_instance_valid(companion): companion.queue_free()
				companion = preload("crossing.gd").new()
				companion.embark(port)
			if port.elapsed>port.DURATION*.48: memory.stamp("afloat",int(-port.from_side))
		if id=="express" and city.line.aboard and city.line.elapsed>1.45:
			if not memory.flag("outage"):
				memory.stamp("outage")
				city.line.sky.select(1)
		if id=="shift" and not city.line.aboard and not city.line.moving() and city.line.station in [0,2]:
			var stop: Vector3=city.line.to_global(Vector3(4.6,.81,city.line.STOPS[city.line.station]))
			if _near(stop,3.) and not memory.flag("arrival"):
				memory.stamp("arrival",1 if city.line.station==0 else 2)
		if id=="shift" and city.line.grid in [1,2]:
			memory.stamp("actual_first",int(memory.data.flags.get("arrival",city.line.grid)))

func refresh():
	var id := memory.id()
	cues.tag.hide()
	cached = {"event":"","line":"","actor":null,"label":"","goal":"","marker":Vector3.INF,"timer":-1.}
	if memory.data.is_empty():
		_goal("Прослушай кассету у входа в экспедицию")
		if not game.world.transient and not memory.locked: _give("spool","Включить кассету")
		return
	_observe()
	var act := E.act(id)
	var here := clampi(city.district-7,0,3)
	if id=="rift" and recover_witness(here): return
	if id=="free":
		var caption := Afterword.inscription(memory,here)
		var mark: Vector3 = [Vector3(-13.44,1.14,27.216),Vector3(7971,1.74,30.4),
			Vector3(12026,2.32,11.1),Vector3(16000,1.7,87.6)][here]
		if _near(mark,17.): cues.show_at(mark,caption)
		_goal("Свободный мир · навести свидетелей")
		_talk(here,"visit","После рейса",Afterword.visit(memory,here))
		cached.goal = caption.replace("\n"," · ")
		return
	if id=="answer":
		Afterword.goal(self,here)
		return
	if id=="credits":
		_give("credits","Титры")
		_goal("Заверши экспедицию")
		return
	if city.aurelia and memory.pick("archive")>=0:
		var archive: Vector3 = city.chapter.HUB+city.chapter.ARCHIVE
		var sent := memory.pick("archive")==0
		cues.show_at(archive+Vector3.UP,"В ЭФИРЕ · ВЕРА" if sent else "АРХИВ ЗАКРЫТ · ЛИЧНО")
		if _near(archive,3.) and act!=here:
			_give("source","Проверить подпись" if sent else "Осмотреть пломбу","sent" if sent else "sealed")
	if act!=here or (not city.active and act!=0):
		var reason: String = ["Сверь плёнку дома","В списке есть подпись Веры","Смена не слышит ответ","Рута сможет прочесть оттиск"][act]
		_goal(reason+". Атлас → "+E.ACTS[act])
		return
	match act:
		0: _morozov(id)
		1: _aurelia(id)
		2: _xinhai(id)
		3: _noctis(id)

func _morozov(id: String):
	if id=="breach":
		if city.active and city.district!=0:
			_goal("Атлас → Северный · пролом у западного щита.")
			return
		const WALL := "morozov/north/demo/floor_00/section_00"
		var slab := Vector3(-5.1,1.4,1)
		var broken: bool = game.world.states[WALL].destroyed
		if not game.mission.completed and game.mission.stage<2:
			_goal("Подъезд → щит у западного тротуара. Отключи питание.",
				Vector3(0,1,-7) if game.mission.stage==0 else Vector3(-5,1,12))
			return
		if not broken and (not memory.flag("under") or not memory.flag("restore")):
			_goal("Западный край первого этажа · открой пролом и послушай под плитой.",slab)
			return
		if not _near(slab,3.8) or not facing(slab):
			_goal("У западного щита посмотри на нижний край пролома.",slab)
			return
		if broken:
			_goal("Верни эту секцию Откатом." if memory.flag("under") else "Подойди к пролому. Пока не возвращай стену.",slab)
			if not memory.flag("under"): _give("under","Слушать под плитой")
			return
		cues.show_at(slab,"Тук · тук     /     Дверь открыта")
		_goal("Два стука за целой стеной. Сравни с голосом под плитой.",slab)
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
			var desk = room.active
			var part := 0 if site=="flat" else 2
			if not desk: return
			if not desk.target[part]:
				_goal("Выдвини ящик под вазой." if part==0 else "Осмотри предмет на рабочем столе.",desk.to_global(desk.point(part)))
				return
			_goal("Сравни находку с записью Лики.")
			_give(site,{"flat":"Слушать кухню","work":"Осмотреть жетон","shop":"Перевернуть ленту"}[site])
		elif not memory.flag("flat"): _goal("Квартира 01 · открой дверь и послушай кухню.",Vector3(-15,1,-.5))
		elif not memory.flag("work"): _goal("Мастерская · сравни жетон с билетом.",Vector3(15,1,8.5))
		else:
			_goal("Чей билет пробит?")
			_give("rooms","Сопоставить улики")
	elif not game.mission.completed: _goal("Передай сигнал у маяка, затем открой Северный.",Vector3(0,1,19))
	elif id=="passenger":
		if city.district!=0: _goal("Атлас → Северный")
		elif not memory.flag("window"):
			# Local frame of the installed, mirrored M10 waiting room.
			var stop = city.tiles[Vector2i.ZERO].get_node("WaitingRoom")
			var seat: Vector3 = stop.to_global(Vector3(2.784,.72,-1.44))
			cues.show_at(seat+Vector3.UP*.23,"07   /   У ОКНА")
			_goal("М10 · посмотри на скамью у бокового окна. Чьё место занято?",seat)
			if _near(seat,2.75) and facing(seat) and book.accessible(seat,3.25):
				_give("window","Место 7 · прочесть след")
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
		_talk(1,id,"Найти Веру на Бирже",["named","reader","blank"][memory.pick("passenger")])
	elif id=="coach":
		_goal("Биржа · поднимись в монорельс и жди объявления.",a.HUB+a.exchange.ENTRY)
		var t: float = a.clock-a.exchange.arrival
		var easy: bool = memory.data.relaxed
		var moving: bool = a.direction==a.exchange.RIDING and a.exchange.release<0. and t>=6. and t<30.
		if moving:
			var board: Node3D = a.exchange.commute.marker
			# The moving indicator is attached to the real car. Keep the
			# caption legible even when the traveller is already outside.
			cues.show_at(board.global_position-Vector3.UP*.26,"07   /   PLEASE EXIT" if book.language=="en" else "07   /   ПРОСЬБА ВЫЙТИ")
		if not memory.flag("listen"):
			if a.direction==0 and memory.flag("on_air"):
				var entry: Vector3=a.HUB+a.exchange.ENTRY
				_goal("Эхо сохранилось у двери Биржи. Вернись к динамику.",entry)
				cues.show_at(entry+Vector3.UP,"BOARD   /   EXIT" if book.language=="en" else "ВОЙТИ   /   ВЫЙТИ")
				if _near(entry,2.4): _give("listen","Разобрать объявление","echo")
			elif moving:
				_goal("Табло сменилось. Сверь билет с окном, пока вагон в пути.")
				_give("listen","У окна · сравнить билет")
			elif a.direction==a.exchange.RIDING: _goal("Платформа · «Просьба войти». Следи за окном.")
			return
		if easy and memory.flag("on_air") and a.direction==0:
			_give("coach","Ответить на запись")
		elif a.direction==a.exchange.RIDING and t>=6. and t<30. and a.exchange.release<0.:
			if t<17. or easy:
				cached.timer = -1. if easy else 17.-t
				var rider = a.exchange.commute.rider
				_give("coach","Ответить в вагоне","coach",rider if rider.seated else null)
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
				if v.mode==expected:
					if not memory.flag("compare"): _give("compare","Наложить билет на карточку")
					else: _give(id,"Сверить корешок")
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
		_goal("Паром у павильона · сравни огни на середине канала.",at)
		if not port or port.index!=1: return
		if port.aboard:
			var u: float = port.elapsed/port.DURATION
			var lit: bool = u>.26 and u<.78
			if lit or memory.data.relaxed:
				var phrase := "●   ●   Два коротких" if memory.pick("lantern")==1 else "━━━━   Один долгий"
				cues.show_at(port.to_global(Vector3(0,2.4,-port.from_side*11.)),phrase)
				var tick := fposmod(port.elapsed,1.)
				var flash := (tick<.18 or (tick>.34 and tick<.52)) if memory.pick("lantern")==1 else tick<.75
				cues.tag.modulate = Color("ffdf98") if flash else Color("ad9676")
				if not memory.flag("beacon"):
					_give("beacon",phrase)
					cached.timer = -1. if memory.data.relaxed else port.DURATION*.78-port.elapsed
					return
			if not memory.flag("water"): _give("water","Слушать воду")
			return
		if memory.flag("afloat") and not city.canal.riding:
			var bank = memory.data.flags.afloat
			if not bank is bool: at=port.to_global(Vector3(0,.81,12.*float(bank)))
			_goal("Повтори огонь на причале высадки.",at)
			if not _near(at,2.25): return
			if not memory.flag("beacon"):
				_goal("Матрос повторяет знак у сходней.",at)
				cues.show_at(at+Vector3.UP*.94,"●    ●" if memory.pick("lantern")==1 else "━━━━")
				_give("beacon","Посмотреть на поручень","shore")
			elif not memory.flag("signal"): _give("signal","Повторить огни")
			else: _give("crossing","Ответить с берега")
	elif id=="express":
		if city.canal.step<3:
			_goal("Сверь путь парома · "+city.canal.STATIONS[city.canal.step],city.canal.target())
		else:
			_goal("Сядь в экспресс. Выбери, где вернуть свет.",Vector3(12011.4,1,32))
			if memory.flag("outage") and (rail.aboard or _near(rail.to_global(Vector3(4.6,1,rail.STOPS[rail.station])),3.5)):
				_goal("Сады или Верфь · реши, куда позвать смену.")
				_give("express","Распределить свет","express",rail.passenger if rail.aboard else null)
	elif id=="shift":
		var first: int = memory.data.paths.first
		var grid: int = rail.grid
		var required := first if grid==0 else (3^grid)
		var actual := int(memory.data.flags.get("actual_first",memory.data.flags.get("arrival",first)))
		if rail.aboard:
			_goal("Встречай смену на платформе · "+rail.TITLES[rail.destination])
			return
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
			var receipt := Vector3(12024,1,-300. if first==1 else 300.)
			if actual!=first: receipt.z = -300. if p.position.z<0. else 300.
			_goal("Перекличка у работающего механизма.",receipt)
			if not _near(receipt,3.5): return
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
			var gate := Vector3(12008,1,32)
			_goal("Вернись к пульту Канала. В списке одно место.",gate)
			if not _near(gate,3.): return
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
			if not memory.flag("walk"):
				escort.sample(street,p.global_position)
				if is_instance_valid(escort.answer):
					_give("walk","Слушать под мостом","walk",escort.answer)
		elif not memory.flag("ink"):
			_goal("У последней мастерской подними печать к свету.",BRIDGE)
			if _near(BRIDGE,3.): _give("ink","Проверить печать")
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
			var beat := int(memory.data.sequence)
			var symbol := 2-beat if proof else beat
			var point := strike_point(tower,symbol)
			var mark: String = ["Огонь","Пружина","Воск"][symbol]
			if gallery.wrong and gallery.reaction>0:
				mark="Знак погас. Начни от "+("воска" if proof else "огня")
			_goal("Звонница · след %d/3. %s. Встань у метки."%[beat+1,mark],point)
			cues.show_at(point+Vector3.UP*.38,mark+"   /   "+str(beat+1))
			for local in 3:
				if not _near(strike_point(tower,local),1.8): continue
				_give("peal",["Отклик фонаря","Отклик часов","Отклик пресса"][local],"peal" if proof else "front")
				cached.tile=local
				break
	elif id=="rift":
		if night.court==1 and p.position.y>23.:
			_goal("Спустись к печатям.",tower.to_global(tower.LAND+Vector3.UP*tower.UP))
		elif night.court!=2 or night.progress<3:
			_goal("Через нижние печати к Разлому.",night.HUB+Vector3.RIGHT*(night.court*100)+night._goal()+Vector3.UP)
		else:
			_goal("У края Разлома выбери исход.",PIT)
			if _near(PIT): _give("rift","Решить судьбу рейса")

func optional() -> Array:
	var id := memory.id()
	var goals := []
	if id in ["answer","credits","free"]: return goals
	var act := E.act(id)
	if id=="press" and not memory.flag("walk"):
		goals.append("Иди рядом с подмастерьем по открытому мосту, затем остановись у него.")
	if not memory.flag(["shop","coffee","water","letter"][act]) and id in ["rooms","catalogue","crossing","peal"]:
		goals.append(E.OPTIONAL[act])
	return goals

func snapshot(locale := "ru") -> Dictionary:
	refresh()
	var id := memory.id()
	var at: Vector3 = cached.marker
	var live: Dictionary = memory.data
	var key: String = opened.get("line",cached.line)
	return {"harmony":memory.harmony(),"frequency_hint":book.EN.hint(self) if locale=="en" else harmony_hint(),"episode":id,"act":E.act(id)+1,"title":book.EN.title(id) if locale=="en" else E.TITLES[id],"required":[book.EN.goal(self) if locale=="en" else cached.goal],
		"optional":optional(),"clue":live.get("scene",""),"clues":live.get("flags",{}).duplicate(true),
		"choices":live.get("choices",{}).duplicate(true),"relationships":live.get("trust",{}).duplicate(),
		"paths":live.get("paths",{}).duplicate(),"phase":"line" if not opened.is_empty() else live.get("phase","start"),
		"resolution":Resolution.describe(live),"checkpoint":live.get("checkpoint",{}).duplicate(true),"notice":live.get("notice",""),"ending":memory.ending(),
		"markers":[{"world":at,"caption":cached.goal}] if at.is_finite() else [],
		"offer":cached.event,"seconds":cached.timer,"speaker":L.LINES[key][0] if key!="" else "",
		"line_id":key,"subtitle":L.text(key,locale) if key!="" else "",
		"answers":answers(locale),"history":live.get("log",[]).duplicate(true)}

func answers(locale := "ru") -> Array:
	var event: String = opened.get("event","")
	if event=="credits" and can_watch():
		return ["Free play","Watch ending"] if locale=="en" else ["В свободный мир","Посмотреть финал"]
	if locale=="en" and event!="":
		var labels: Array=book.EN.ACTIONS[event].duplicate()
		if event=="rift" and not memory.harmony(): labels.resize(2)
		if event=="lantern" and memory.pick("archive")==1: labels[0]="Relay the knock"
		return labels
	if event in ["visit","replay","source"]: return ["Закрыть"]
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
	elif event=="spool" and memory.data.is_empty() and not game.world.transient and not memory.locked:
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
	shot = lens.global_basis
	focus = shot
	if is_instance_valid(witness):
		var offset: Vector3 = witness.global_position+Vector3.UP*(1.18 if witness.seated else 1.53)-lens.global_position
		if offset.length_squared()>.04 and -shot.z.dot(offset.normalized())>.62:
			focus = Basis.looking_at(offset,Vector3.UP)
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
	if book.steady: ease=0.
	lens.fov = fov-3.6*ease
	lens.global_basis = shot.slerp(focus,ease*.75)
	if is_instance_valid(witness) and witness.is_inside_tree() and witness is Actor:
		var offset: Vector3 = witness.to_local(p.global_position)
		var yaw := clampf(atan2(-offset.x,-offset.z),-.72,.72)
		var aside:=0.
		if opened.event=="reader": aside=-.49 if memory.pick("passenger")==0 else .39
		if opened.event=="passenger": aside=.47
		if opened.event=="visit": aside=-.42 if memory.ending()=="stay" else .25
		witness.looking = lerpf(yaw*u,aside,smoothstep(.8,1.38,pose_age)*(1.-smoothstep(1.7,2.5,pose_age)))
		if not witness.seated:
			witness.transform = start_pose*Transform3D(Basis(Vector3.UP,yaw*.45*u),Vector3.ZERO)
		witness._apply(minf(dt,.05))
	if (opened.event=="credits" and pose_age<1.6) or (confirm>=0 and pose_age-before_commit<.5): game.get_node("TouchControls").overlay.queue_redraw()

func cancel():
	if opened.is_empty(): return
	if is_instance_valid(lens):
		lens.fov = fov
		if lens.is_inside_tree(): lens.global_basis = shot
	if is_instance_valid(witness):
		previous_speaker=witness
		linger=Time.get_ticks_msec()+1700.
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
	if id in ["window","compare","beacon","signal","shift","ink","answer","knock_back","under","breach"]: p.viewmodel.play_action("interact")
	cues.play(opened.line)
	if id=="beacon": cues.play("beacon" if memory.pick("lantern")==1 else "long")
	match id:
		"spool":
			if not city.active: game.get_node("Weather").set_weather(2)
		"passenger": game.get_node("Weather").set_weather(0 if choice==0 else 1)
		"receiver": city.signals = game.world.progress.relays
		"reader":
			gallery.respond(witness,choice==0)
		"coach","late":
			city.chapter.set_rain(id=="late" or choice==0)
		"lantern": city.line.sky.select(3 if choice==0 else 1)
		"crossing":
			city.line.sky.select(2 if choice==0 else 3)
			if is_instance_valid(companion): companion.join(choice==0)
		"express": city.line.sky.select(3 if choice==1 else 1)
		"shift": city.line.sky.select(0 if choice==1 else 1)
		"press": game.get_node("Climate").noctis_mode = 2 if choice==0 else 1
		"peal":
			var bell = city.night_city.tower
			if memory.id()=="rift":
				bell.sound.stop()
				bell.swing=4.
				cues.play("empty")
			elif memory.data.sequence>0: bell._strike()
			else:
				gallery.miss()
				cues.play("miss")
		"rift":
			var air = game.get_node("Climate")
			air.noctis_mode = [2,1,0][choice]
			air._process(0.)
			game.world.save_world()

# Watching is optional. Only the original CH0 commits credits -> free.
var presented:=""
func can_watch()->bool:
	var key:=Resolution.committed(memory.data)
	var film=game.get_node_or_null("CutsceneDirector")
	return key!="" and key!=presented and film!=null and film.mode==""

func _watch(key:String,slot:String,token:int):
	if not is_inside_tree() or game.leaving or slot!=game.save_slot or memory.id()!="credits" or not can_watch(): return
	if key!=Resolution.committed(memory.data): return
	var film=game.get_node("CutsceneDirector")
	if not film.valid(token): return
	var marker:Node3D=p
	if memory.ending()=="stay" and p.interior_world.inside and is_instance_valid(p.interior_world.active):
		marker=p.interior_world.active
	elif memory.ending()=="chorus" and city.night_city and city.night_city.tower:
		marker=city.night_city.tower
		if is_instance_valid(marker) and marker.global_position.distance_to(p.global_position)>12.: marker=p
	elif memory.ending()=="depart" and city.aurelia and is_instance_valid(city.chapter.exchange.commute.rider):
		marker=city.chapter.exchange.commute.rider
	var tag:=slot+".ticket."+key+"."+str(memory.data.log.size())
	if film.present(key,marker,tag,token): presented=key

func answer(number: int, accept := false) -> bool:
	if opened.is_empty() or mode!=memory.id() or number<0 or number>=answers().size(): return false
	var event: String = opened.event
	if event=="credits" and number==1 and can_watch():
		var film=game.get_node("CutsceneDirector")
		_watch.call_deferred(Resolution.committed(memory.data),game.save_slot,film.generation)
		cancel()
		return true
	if event=="source" and (not city.aurelia or not _near(city.chapter.HUB+city.chapter.ARCHIVE,3.)): return false
	if event=="visit":
		var key := "visit_"+str(clampi(city.district-7,0,3))
		if not memory.flag(key) and not memory.stamp(key):
			hint=memory.error
			return false
	if event in ["replay","visit","source"]:
		cancel()
		return true
	if event!="spool":
		refresh()
		if event!=cached.event:
			hint = "Сцена изменилась. Вернись к свидетелю."
			return false
	if event=="peal":
		# A right answer given at the wrong plate cannot ring it remotely.
		var needed:=int(memory.data.sequence)
		if memory.pick("press")==1: needed=2-needed
		if number==needed and number!=cached.tile:
			hint="Под ногами другой знак. Посмотри на оттиск у края."
			gallery.miss()
			return false
	if event=="signal" and number!=memory.pick("lantern"):
		hint = "Никто не вышел. Вспомни знак с воды. Он записан в билете."
		return false
	if event=="compare" and number==0:
		hint = "Если бы имя уже было на карточке, краска ушла бы в ямки. Проверь края."
		return false
	if event=="receiver" and number==0:
		hint = "Шумы в семи записях совпали. Это один состав."
		return false
	if E.CHOICES[event].size()>1 and event!="peal":
		if not accept or confirm!=number:
			confirm = number
			before_commit=pose_age
			hint = consequence(event,number)
			return false
	if event in ["archive","rift","shift","passenger"] and pose_age-before_commit<.32:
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
	set_process_input(memory.id() in ["archive","rift"])
	cancel()
	changed.emit()
	return true

func consequence(event: String, number: int) -> String:
	match event:
		"passenger": return ["Вера увидит Лику. Семён потеряет свой билет.","Семён останется в списке. Имя Лики до Биржи не дойдёт.","Семён отправит пустую строку. Вера не станет заполнять её за тебя."][number]
		"archive": return ["Город услышит запись. Подпись выдаст источник Веры.","Только Лика получит ленту. Смене придётся искать огни."][number]
		"shift": return ["Лика получит место. Смена останется. Третья частота закроется.","Поедет смена. Лике придётся держать дверь."][number]
		"rift": return ["Рейс уйдёт без Лики. Останется твой голос. Вернуть вечер нельзя.","Семь минут с Ликой. Остальные снова забудут поездку.","Все шесть сохранят память. У Орры останется твой голос."][number]+" "+Resolution.preview(memory.data,number)
	return "После подтверждения Откат вернёт вещи, но не изменит этот ответ."

static func strike_point(tower, symbol: int) -> Vector3:
	# Three solid patches on the east gallery, outside the moving shaft.
	return tower.to_global(tower.BELL+Vector3(-3 if symbol!=1 else 0,1,(symbol-1)*4))

func harmony_hint() -> String:
	if memory.pick("shift")==0: return "Место оставлено Лике. Без смены совместный ответ невозможен."
	var lack := []
	if not memory.flag("flat"): lack.append("стук на кухне")
	if not memory.flag("walk") and not memory.flag("water"): lack.append("вода парома или шаги на мосту")
	if memory.trust("vera")<=0: lack.append("Вера на Бирже")
	if memory.trust("jun")<=0: lack.append("Цзюнь у фонарей")
	if memory.pick("shift")<0: lack.append("место смене")
	return "Третья частота · "+(", ".join(lack) if lack else "все голоса слышны")

func recover_witness(here: int) -> bool:
	if memory.pick("shift")!=1 or memory.harmony(): return false
	if here==1 and memory.trust("vera")<=0:
		_talk(1,"amend","Верни Вере копию")
		return true
	if here==2:
		var pier = city.canal.port(city)
		if pier and pier.index==1 and pier.aboard and not memory.flag("water"):
			_give("water","Слушать воду")
			return true
		if memory.trust("jun")<=0:
			_talk(2,"count","Перекличка с Цзюнем")
			return true
		if not (memory.flag("walk") or memory.flag("water")):
			_goal("Сядь на паром у фонарей. Послушай ответ Орры.",Vector3(12026,1,12))
			return true
	if here==3 and not (memory.flag("water") or memory.flag("walk")):
		escort.sample(city.night_city.streets,p.global_position)
		if is_instance_valid(escort.answer):
			_give("walk","Слушать под мостом","walk",escort.answer)
			return true
	return false
