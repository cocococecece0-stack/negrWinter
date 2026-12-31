extends "res://native/mobile/cases.gd"
## Adapter only. All input, safe areas, pause and navigation stay in the
## expedition's existing field overlay. Side cases retain the base methods.
const E = preload("episodes.gd")
const L = preload("lines.gd")
const Slots = preload("slots.gd")
var ticket
var inspection=preload("inspection.gd").new()
var overlay
var replay_index := -1
var slot := -1
const EN=preload("english.gd")
var language := "ru"
var steady := false

func _title(id: String) -> String:
	return EN.title(id) if language=="en" else E.TITLES[id]

func track(chart):
	super.track(chart)
	ticket = scene.get_node_or_null("Campaign")
	if not ticket: return
	ticket.refresh()
	if not ticket.tracking: return
	var live = ticket.cached
	if not ticket.memory.data.is_empty():
		chart.goal3 = live.marker
		if live.goal!="":
			primary = EN.goal(ticket) if language=="en" else live.goal
			chart.goal_name = primary
		if not action and ticket.memory.id()!="free":
			action = "TICKET"
			tip = "Current goal" if language=="en" else "Текущая цель"
	if live.event!="":
		action = "OPEN_TICKET"
		tip = (str(EN.ACTIONS[live.event][0]) if language=="en" else live.label)+("  %d с"%ceili(live.timer) if live.timer>0. else "")

func subtitle() -> String:
	if action in ["OPEN_TICKET","TICKET"]: return _title(ticket.memory.id())
	return PEOPLE[index] if action=="DIALOG" else TITLES[index]

func interrupt():
	if is_instance_valid(overlay) and overlay.sheet=="LINE": overlay.close()
	elif is_instance_valid(ticket): ticket.cancel()

func dismiss():
	if is_instance_valid(ticket): ticket.cancel()

func _line(ui, event: String, key: String=""):
	if ticket.begin(event,key):
		inspection.open(event)
		overlay = ui
		ui.open("LINE")

func choose(ui,key: String):
	if not is_instance_valid(ticket): return super.choose(ui,key)
	match key:
		"OPEN_TICKET":
			ui.sync()
			_line(ui,ticket.cached.event)
		"TICKET":
			ui.sync()
			replay_index = ticket.memory.data.get("log",[]).size()-1
			ui.open("TICKET")
		"START":
			ticket.tracking = true
			_line(ui,"spool")
		"FOLLOW":
			ticket.tracking = true
			selected = -2
			ui.chart.place_pin(scene,Vector2.INF)
			ui.close()
		"SIDE":
			ticket.tracking = false
			ui.open("LOG")
		"RELAX":
			var data: Dictionary = ticket.memory.data.duplicate(true)
			data.relaxed = not data.relaxed
			ticket.memory.write(data)
		"LANG": language = "en" if language=="ru" else "ru"
		"LENS": steady=not steady
		"REWIND_LINE":
			replay_index = posmod(replay_index-1,ticket.memory.data.log.size())
		"PLAY_LINE": _line(ui,"replay",ticket.memory.data.log[replay_index].line)
		"SLOTS": ui.open("SLOTS")
		"LOAD_TICKET":
			if ui.chart.aboard or slot<0: return
			ui.close()
			Slots.switch.call_deferred(scene,slot)
		"NO":
			ticket.confirm = -1
			ticket.hint = ""
		"KEEP":
			if ticket.answer(ticket.confirm,true): ui.close()
		_:
			if key in ["CH0","CH1","CH2"]:
				if inspection.kind!="":
					inspection.select(int(key.right(1)))
					ticket.cues.play("paper")
					ui.regions.clear()
				elif ticket.answer(int(key.right(1))): ui.close()
			elif key in ["SL0","SL1","SL2"]:
				slot = int(key.right(1))
				ui.open("SWITCH")
			else:
				if key in ["TRACK","STORY"]: ticket.tracking = key=="STORY"
				super.choose(ui,key)

func _row(ui,q: Vector2,w: float,y: float,keys: Array,labels: Array):
	var dx := (w-48.)/keys.size()
	for j in keys.size():
		ui.option(keys[j],Rect2(q+Vector2(28.+dx*j,y),Vector2(dx-9.,86.)),labels[j],j==0)

func _say(ui,q: Vector2,w: float,y: float,content: String,lines:=3):
	ui.draw_multiline_string(ThemeDB.fallback_font,q+Vector2(31,y),content,HORIZONTAL_ALIGNMENT_LEFT,w-62,21,lines,G.PEARL)

func draw_page(ui,q: Vector2,w: float,sheet: String):
	if sheet not in ["TICKET","LINE","SLOTS","SWITCH"]:
		super.draw_page(ui,q,w,sheet)
		if sheet=="LOG" and ticket:
			ui.option("TICKET",Rect2(q+Vector2(w-372,5),Vector2(225,86)),"Обратный билет",true)
		return
	var m = ticket.memory
	var en := language=="en"
	if sheet in ["TICKET","LINE"]:
		ui.option("LANG",Rect2(q+Vector2(w-230,5),Vector2(82,78)),"RU" if en else "EN")
		ui.option("LENS",Rect2(q+Vector2(w-405,5),Vector2(166,78)),("Fixed view" if steady else "Follow gaze") if en else ("Без движения" if steady else "За взглядом"))
	if sheet=="LINE" and not ticket.opened.is_empty():
		if inspection.kind!="":
			inspection.draw(self,ui,q,w,language=="en")
			return
		if ticket.opened.event=="credits":
			_credits(ui,q,w,en,m)
			return
		var key: String = ticket.opened.line
		var line: Array = L.LINES[key]
		G.text(ui,q+Vector2(32,132),(EN.NAMES if en else E.PEOPLE)[line[0]]+"   /   "+_title(m.id()),w-60,23,G.GOLD)
		_say(ui,q,w,194,L.text(key,language),4)
		var hint: String = ticket.hint
		if key=="spool" and hint=="": hint = "Откат предмета вернёт вещь, Откат сектора — механизмы. Люди помнят слова."
		if key in ["peal","front"] and hint=="": hint = "Удар %d из 3. Фонарь зажигает часы, часы будят пресс."%(int(m.data.sequence)+1)
		if key in ["rift","shift"] and hint=="": hint = ticket.harmony_hint()
		if key in ["beacon","shore"]: hint = "●   ●    Два коротких" if m.pick("lantern")==1 else "━━━━   Один долгий"
		_say(ui,q,w,333,EN.line_hint(ticket,key) if en else hint,2)
		var labels: Array = ticket.answers(language)
		if ticket.confirm!=-1:
			if ticket.opened.event in ["archive","rift","passenger","shift"] and ticket.pose_age-ticket.before_commit<.32:
				var f: float=(ticket.pose_age-ticket.before_commit)/.32
				ui.draw_rect(Rect2(q+Vector2(32,440),Vector2((w-64)*f,3)),G.GOLD)
				_row(ui,q,w,463.,["NO"],["Change choice" if en else "Изменить выбор"])
				return
			_row(ui,q,w,420.,["KEEP","NO"],["Confirm · "+str(labels[ticket.confirm]),"Change choice"] if en else ["Закрепить · "+str(labels[ticket.confirm]),"Изменить выбор"])
		else: _row(ui,q,w,420.,["CH0","CH1","CH2"].slice(0,labels.size()),labels)
		return
	if sheet=="SLOTS":
		_say(ui,q,w,168,"Slots are independent. An empty slot starts a new expedition." if en else "Экспедиции независимы. Пустой слот начнёт историю заново. Возврат в другой слот сохранит его решения.")
		var names := []
		for i in 3:
			var exists := FileAccess.file_exists("user://worlds/%s/%s.json"%[Slots.KEYS[i],scene.world.sector_id])
			names.append("%d · "%(i+1)+(("Current" if Slots.KEYS[i]==scene.save_slot else ("Continue" if exists else "New game")) if en else ("Текущий" if Slots.KEYS[i]==scene.save_slot else ("Продолжить" if exists else "Новая игра"))))
		_row(ui,q,w,345.,["SL0","SL1","SL2"],names)
		return
	if sheet=="SWITCH":
		_say(ui,q,w,176,"Switch to slot %d? The current expedition keeps its choices."%(slot+1) if en else "Сохранить текущую экспедицию и открыть слот %d? Сюжет и механизмы останутся в каждом слоте."%(slot+1))
		_row(ui,q,w,340.,["LOAD_TICKET","SLOTS"],["Switch","Cancel"] if en else ["Перейти","Отмена"])
		return
	var log: Array = m.data.get("log",[])
	G.text(ui,q+Vector2(31,130),str(E.act(m.id())+1)+"   /   "+_title(m.id()),w-64,23,G.GOLD)
	_say(ui,q,w,187,EN.goal(ticket) if en else (m.error if m.error!="" else ticket.cached.goal),2)
	var note: String = m.data.get("notice","Два стука. На старой ленте Лики кто-то дышит.")
	if m.id() in ["rift","shift","press","mirror","peal"]: note=ticket.harmony_hint()
	var optional: Array = ticket.optional()
	_say(ui,q,w,250,EN.hint(ticket) if en else note,2)
	if optional and not en: G.text(ui,q+Vector2(31,306),"По желанию · "+optional[0],w-62,17,G.GOLD)
	var menu := ["START" if m.data.is_empty() else "FOLLOW","SIDE"]
	var labels := ["Play" if m.data.is_empty() else "Track","Side cases"] if en else ["Включить" if m.data.is_empty() else "Вести", "Поручения"]
	if m.locked:
		menu.pop_front()
		labels.pop_front()
	if not ui.chart.aboard and (not scene.world.transient or m.locked):
		menu.append("SLOTS")
		labels.append("Slots" if en else "Слоты")
	_row(ui,q,w,327.,menu,labels)
	if not log.is_empty():
		replay_index = clampi(replay_index,0,log.size()-1)
		_row(ui,q,w,428.,["REWIND_LINE","PLAY_LINE","RELAX"],["‹ %d / %d"%[replay_index+1,log.size()],
			_title(log[replay_index].scene),("No timer" if not m.data.relaxed else "Timed") if en else ("Без таймера" if not m.data.relaxed else "С таймером")])

func _credits(ui,q,w,en: bool,m):
	var end := int(m.pick("rift"))
	var note: String=(["22:38   /   Lika on the platform","22:37   /   Tea for two","07   /   Six voices, one arrival"] if en else ["22:38   /   Лика на платформе","22:37   /   Чай на двоих","07   /   Шесть голосов, одно прибытие"])[end]
	G.text(ui,q+Vector2(28,139),"RETURN TICKET" if en else "ОБРАТНЫЙ БИЛЕТ",w-56,32,G.GOLD,true)
	if not en: note=ticket.Resolution.TITLES.get(ticket.Resolution.committed(m.data),"Обратный билет")+"   /   "+note
	G.text(ui,q+Vector2(28,185),note,w-56,22,G.PEARL,true)
	var names:=["Semyon","Vera","Jun","Ruta"] if en else ["Семён","Вера","Цзюнь","Рута"]
	var cities:=["Morozov","Aurelia","Xinhai","Noctis"] if en else E.ACTS
	var spacing: float=(w-110.)/4.
	for i in 4:
		var at: Vector2=q+Vector2(55.+spacing*(.5+i),269.)
		if i<3: ui.draw_line(at,at+Vector2.RIGHT*spacing,Color("8b846a"),2.)
		var lit: bool=ticket.pose_age>=.38*i
		ui.draw_circle(at,6.,G.GOLD if lit else Color("8b846a"))
		G.text(ui,at-Vector2(spacing*.5,29.),cities[i],spacing,17,G.PEARL,true)
		G.text(ui,at+Vector2(-spacing*.5,28.),names[i],spacing,21,G.GOLD if lit else G.PEARL,true)
	G.text(ui,q+Vector2(28,350),"Lika    ·    Father    ·    Courier    /    Orra" if en else "Лика    ·    Отец    ·    Курьер    /    Орра",w-56,20,G.PEARL,true)
	G.text(ui,q+Vector2(28,388),"negrWinter    /    Tide Hour" if en else "negrWinter    /    Час прилива",w-56,17,G.GOLD,true)
	var labels:Array=ticket.answers("en" if en else "ru")
	_row(ui,q,w,431.,["CH0","CH1"] if labels.size()==2 else ["CH0"],labels)
