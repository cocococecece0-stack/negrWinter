extends "../theme/sheet.gd"
const P=preload("ports.gd")
const Album=preload("album.gd")
const S=preload("../session.gd")
const APPS:={"messages":"Сообщения","spark":"Искра","gallery":"Камера","nav":"Навигатор","radio":"Радио","notes":"Досье","echo":"Эхо"}
const BAG:={"pocket":"При себе","clues":"Улики и письма","clothing":"Одежда","trunk":"Багажник"}
const LOG:={"contacts":"Люди","events":"Хронология","notes":"Записи"}
const LABEL:={"answer":"Позвонить","end_call":"Закончить","read":"Прочитать","reply":"Ответить","invite":"Предложить встречу","decline":"Отказаться","stop_contact":"Прервать контакт","use":"Использовать","equip":"Надеть","play":"Слушать","stop":"Стоп","favourite":"В избранное","restore":"Восстановить","replay":"Повторить голос","talk":"Поговорить","help":"Помочь","ride":"Подвезти","share":"Поделиться"}
const EMPTY:={"messages":"Здесь появятся полученные сообщения и записи разговоров.","echo":"Пока слышен только собственный голос.","spark":"Сейчас нет доступных знакомств.","radio":"Аудиокаталог недоступен. Звук игры не меняется.","trunk":"Подойдите к доступному багажнику.","notes":"Здесь останутся найденные записи.","contacts":"Пока нет записанных встреч.","clues":"Нет собранных улик и писем.","events":"Хронология пуста.","clothing":"Гардероб недоступен.","pocket":"Нет предметов для быстрого выбора."}
var ports:=P.new()
var album
var lens:=preload("lens.gd").new()
var page_index:=0
var pending:=""
var note:=""
var box:=Rect2()
var entry:={}
var busy:=false
var epoch:=0
var series:={}
var stream:=[]
var group:=""
const BADGE:={"pocket":"pocket","clues":"notes","trunk":"trunk","clothing":"clothing","events":"time","contacts":"people"}

func mount(hub,initial:String):
	group=initial
	series=BAG if initial=="items" else LOG if initial=="people" else APPS
	if initial=="items": initial="pocket"
	if initial=="people": initial="contacts"
	ports.refresh(hub)
	if ports.ledger and ports.ledger.has_signal("rewind_started"): ports.ledger.connect("rewind_started",on_rewind)
	super(hub,initial)

func on_rewind(_transaction):
	suspend()
	if is_inside_tree(): h.close()

func build():
	h.background.color=Color.TRANSPARENT if active=="lens" else Color("0c0e11a1")
	if active=="lens":
		photo_bar()
		return
	var w:=minf(1020.,area.size.x*.88)
	var ht:=minf(685.,area.size.y)
	var body:=Rect2(area.get_center()-Vector2(w,ht)*.5,Vector2(w,ht))
	rectangle(body,Color("141619fc"),26)
	var x:=body.position.x+26.
	var y:=body.position.y+12.
	var width:=w-52.
	var nameplate:String={"items":"Вещи и улики","people":"Люди и хронология"}.get(group,"Телефон")
	var region:String=P.LABELS[ports.scope.region_id]
	text(nameplate,Rect2(x,y,width*.39,54),24,T.PAPER)
	text(region+"   "+str(ports.model.get("clock","")),Rect2(x+width*.4,y,width*.34,54),18,T.GOLD)
	btn("back","Назад" if stack or group=="echo" else "Закрыть",Rect2(x+width-130,y,130,54))
	if active=="phone":
		launcher(x,y+70.,width,ht-103.)
		return
	var rail:=clampf(width*.26,205.,280.)
	var row:=clampf((ht-84.)/series.size(),58.,74.)
	for i in series.size():
		var key:String=series.keys()[i]
		var suffix:="  ·  %d"%int(ports.model.unread) if key=="messages" and ports.model.get("unread",0)>0 else ""
		var app:=btn("app/"+key,series[key]+suffix,Rect2(x,y+61+i*row,rail,row-4.),key==active)
		app.alignment=HORIZONTAL_ALIGNMENT_LEFT
		mark(app,BADGE.get(key,key),24)
	box=Rect2(x+rail+24,y+62,width-rail-24,ht-94)
	if active=="nav": navigation()
	elif active=="gallery": gallery()
	else: reader()
	if note!="": text(note,Rect2(box.position.x,box.end.y-98,box.size.x,35),16,T.GOLD)

func launcher(x:float,y:float,w:float,available:float):
	var sidebar:=floorf(w*.36)
	var left_box:=Rect2(x,y,sidebar,available)
	rectangle(left_box,Color("1b1e23"))
	var padding:=19.
	text("В ПУТИ",Rect2(x+padding,y+10,sidebar-2*padding,40),16,T.GOLD)
	var chapter:String=h.host.chart.chapter if h.field else P.sentence(h.game.chapters[h.game.stage])
	text(chapter,Rect2(x+padding,y+59,sidebar-2*padding,90),27,T.PAPER,true)
	var goal:String=h.host.chart.goal_name if h.field else preload("../hud/readout.gd").objective(h.game)
	text(goal,Rect2(x+padding,y+158,sidebar-2*padding,maxf(60.,available-322.)),19,T.MUTED,true)
	for i in 2:
		var id:String=["local","items"][i]
		var quick:=btn(id,["Карта","Вещи и улики"][i],Rect2(x+12,left_box.end.y-131+60*i,sidebar-24,54))
		mark(quick,["map","pocket"][i],23)
	var deck_x:=left_box.end.x+17
	var width:=(w-sidebar-29.)*.5
	var row:=minf(115.,available*.25)
	for i in APPS.size():
		var key:String=APPS.keys()[i]
		var label:String=APPS[key]
		if key=="messages" and ports.model.get("unread",0)>0: label+="  ·  %d"%int(ports.model.unread)
		var card:=btn("app/"+key,label,Rect2(deck_x+i%2*(width+12.),y+floori(i/2.)*row,width,row-9.))
		card.alignment=HORIZONTAL_ALIGNMENT_LEFT
		mark(card,key,32)
	var prefs:=btn("settings","Настройки",Rect2(deck_x+width+12.,y+3.*row,width,row-9.))
	prefs.alignment=HORIZONTAL_ALIGNMENT_LEFT
	mark(prefs,"settings",32)

func headline(meta:String,title:String):
	text(meta,Rect2(box.position,Vector2(box.size.x,32)),17,T.GOLD)
	text(title,Rect2(box.position+Vector2(0,38),Vector2(box.size.x,78)),25,T.PAPER,true)

func paragraph(copy:String):
	text(copy,Rect2(box.position+Vector2(0,116),box.size-Vector2(0,222)),19+O.values.text_scale,T.MUTED,true)

func action_strip(actions:Dictionary):
	var span:=box.size.x/maxi(1,actions.size())
	for i in actions.size():
		var id:String=actions.keys()[i]
		btn(id,actions[id],Rect2(box.position.x+i*span,box.end.y-58,span-6,56),i==0)

func reader():
	stream=ports.library(h,active)
	if stream.is_empty():
		entry={}
		headline(series[active],"В багажнике нет вещей." if active=="trunk" and ports.model.get("near_trunk",false) else EMPTY.get(active,"Записей пока нет."))
		if h.field and active in ["notes","events","clues","pocket","contacts"]: action_strip({"fieldbook":"Открыть полевой журнал"})
		elif active in ["clues","notes"]: action_strip({"people":"К хронологии"})
		return
	page_index=clampi(page_index,0,stream.size()-1)
	entry=stream[page_index]
	var mark:="  ·  Закреплено" if entry.get("pinned",false) else ""
	if entry.has("count"): mark+="   × %d"%int(entry.count)
	headline("%s   /   %d из %d"%[series[active],page_index+1,stream.size()]+mark,str(entry.get("title","Запись")))
	paragraph(str(entry.get("body","")))
	if pending!="":
		action_strip({"cancel":"Отмена","confirm":"Подтвердить"})
		return
	var ops:={}
	if stream.size()>1: ops={"prev":"Раньше","next":"Дальше"}
	if entry.has("new_slot"):
		ops.next_cycle="Новый виток"
		action_strip(ops)
		return
	if active=="echo" and entry.get("temporary",false):
		ops.chrono=entry.get("button","Пройти след" if entry.id=="trace" else "Откатить")
		action_strip(ops)
		return
	for key in LABEL:
		if ports.offers(key,entry.id) and ops.size()<4:
			ops["do/"+key]=entry.get("button",LABEL[key])
	if ops.size()<3:
		if active in ["notes","messages"]: ops.items="К уликам"
		elif active=="clues": ops.people="К истории"
		elif h.field: ops.fieldbook="Журнал"
		elif active=="events": ops.local="Карта"
	action_strip(ops)

func navigation():
	var radar=h.host.chart if h.field else (h.host.touch.radar if h.host.touch else h.host.atlas.guide)
	var label:String="Метка на карте" if radar.pin.is_finite() else (h.host.chart.goal_name if h.field else preload("../hud/readout.gd").objective(h.game))
	var summary:="Выберите место на карте"
	if radar.target.is_finite():
		if radar.route.is_empty(): summary=radar.gps.why if h.field else "Нет доступного пути"
		elif h.field: summary="%d м   ·   %s"%[roundi(radar.gps.metres),radar.gps.cue]
		else:
			var metres:=0.
			for i in range(1,radar.route.size()): metres+=radar.route[i].distance_to(radar.route[i-1])
			summary="По маршруту   ·   %d м"%roundi(metres)
	var weather:String=str(ports.model.get("weather","Нет прогноза")) if h.field else ["Дождь","Ясно","Гроза"][h.game.weather]
	var vehicle:String=str(ports.model.get("vehicle","")) if h.field else ("За рулём   ·   %d км/ч"%roundi(absf(h.game.car.velocity)*3.6) if h.game.car.occupied else "До машины   ·   %d м"%roundi(h.game.hero.global_position.distance_to(h.game.car.global_position)))
	headline("Маршрут   /   "+P.LABELS[ports.scope.region_id],label)
	paragraph(summary+"\n\n"+weather+"\n"+vehicle)
	action_strip({"local":"Открыть карту","world":"Весь мир"})

func gallery():
	if not album: album=Album.new(ports.scope.slot)
	var n:int=album.files.size()
	if n==0:
		headline("Галерея","Ваш первый кадр")
		paragraph("Сохраняется только вид из игры. Снимки свободной камеры не становятся уликами.")
		action_strip({"lens":"Открыть камеру"})
		return
	page_index=clampi(page_index,0,n-1)
	var file:String=album.files[page_index]
	var tags:Dictionary=album.metadata(file)
	text("%s   ·   %d из %d"%[P.LABELS.get(tags.get("region_id",""),"Галерея"),page_index+1,n],Rect2(box.position,Vector2(box.size.x,34)),18,T.GOLD)
	var frame:=TextureRect.new()
	frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.position=box.position+Vector2(0,36)
	frame.size=box.size-Vector2(0,140)
	add_child(frame)
	var img:=Image.load_from_file(album.folder+file)
	if img: frame.texture=ImageTexture.create_from_image(img)
	var actions:={"lens":"Камера"}
	if n>1: actions.merge({"prev":"Раньше","next":"Дальше"})
	if not tags.get("pinned",false): actions.delete="Удалить"
	action_strip(actions if pending=="" else {"cancel":"Отмена","confirm":"Удалить кадр"})

func photo_bar():
	var x:=area.position.x
	var y:=area.end.y-60
	btn("back","Назад",Rect2(x,y,118,56))
	btn("shoot","Снять",Rect2(area.end.x-150,y,150,56),true)
	var span:=minf(134.,(area.size.x-300.)/6.)
	for i in 6: btn("step"+str(i),["Влево","Вперёд","Вправо","Назад ↓","Выше","Ниже"][i],Rect2(x+132+span*i,y,span-5,56))
	text("Свободная камера   ·   Проведите для поворота",Rect2(area.position,Vector2(530,53)),18,T.PAPER)
	btn("framing","Кадр 16:9",Rect2(area.end.x-294,area.position.y,146,54),lens.guides)
	btn("zoom","Зум  ·  "+lens.zoom_label(),Rect2(area.end.x-140,area.position.y,140,54))
	queue_redraw()

func _draw():
	if active!="lens" or not lens.guides: return
	var dims:=size
	var width:=minf(dims.x,dims.y*16./9.)
	var frame:=Rect2((dims-Vector2(width,width*9./16.))*.5,Vector2(width,width*9./16.))
	draw_rect(frame,Color("d8b46c92"),false,1.)
	for i in [1,2]:
		var t:=float(i)/3.
		var at:=frame.position+frame.size*t
		draw_line(Vector2(at.x,frame.position.y),Vector2(at.x,frame.end.y),Color("ffffff42"),1.)
		draw_line(Vector2(frame.position.x,at.y),Vector2(frame.end.x,at.y),Color("ffffff42"),1.)

func shoot():
	if busy or not lens.view or DisplayServer.get_name()=="headless": return
	busy=true
	var token:=epoch
	hide()
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or token!=epoch: return
	show()
	busy=false
	if get_viewport().get_camera_3d()!=lens.view or not ports.current_scope(): return
	var data:=ports.model.duplicate()
	data.zoom=lens.magnification()
	if not h.field: data.weather=["Дождь","Ясно","Гроза"][h.game.weather]
	var ok:bool=album.add(get_viewport().get_texture().get_image(),ports.scope,data,true)
	back()
	note="Снимок в галерее" if ok else "Не удалось записать снимок"
	rebuild()

func handle(e:InputEvent)->bool:
	if busy: return true
	if active=="lens":
		if e is InputEventScreenTouch and e.pressed:
			for b in items.values():
				if b.get_global_rect().has_point(e.position): return super(e)
		if (not (e is InputEventScreenTouch or e is InputEventScreenDrag) or not fingers.has(e.index)) and lens.input(e): return true
	return super(e)

func choose(id:String):
	if busy: return
	note=""
	if id=="back": back(); return
	if id.begins_with("app/"):
		if active=="phone": stack.append("phone")
		page_index=0
		pending=""
		active=id.substr(4)
		ports.refresh(h)
	elif id.begins_with("step"):
		lens.shift([Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.UP,Vector3.DOWN][int(id.substr(4))])
		return
	elif id.begins_with("do/"):
		var op:=id.substr(3)
		if entry.get("confirm","")!="":
			pending=entry.id
			note=entry.confirm
		elif active=="radio" and op in ["play","stop"]:
			ports.tune(entry.id)
			ports.refresh(h)
		elif op=="restore":
			pending=entry.id
			note="Изменится выбранная зона. Продолжить?"
		else:
			if send(op,entry.id) and op=="answer":
				h.close()
				return
	else:
		match id:
			"local","fieldbook":
				var owner=h.host
				var field:bool=h.field
				h.close()
				if field: owner.open("ATLAS" if id=="local" else "FIELD_NOTES")
				else: owner.toggle("map")
				return
			"world","settings","items","people": h.go(id); return
			"prev","next": page_index=posmod(page_index+(1 if id=="next" else -1),album.files.size() if active=="gallery" else stream.size())
			"lens":
				if lens.start(h): push("lens"); return
				note="Камера сейчас недоступна"
			"framing": lens.guides=not lens.guides
			"zoom": lens.change_zoom()
			"shoot": shoot(); return
			"next_cycle":
				if active!="notes" or not entry.has("new_slot"): return
				pending=entry.id
				note="Начать в пустом слоте? Текущий мир сохранится."
			"delete":
				pending=album.files[page_index]
				note="Удалить снимок с устройства?"
			"chrono":
				if active!="echo" or not entry.get("temporary",false): return
				if entry.id=="trace":
					if ports.timeline_action(entry.id,false):
						h.close()
						return
					note="След уже исчез"
				else:
					pending=entry.id
					note=entry.get("question","Вернуть одно действие? Остальная история сохранится.")
			"confirm":
				if pending.is_empty(): return
				if active=="gallery":
					if not album.remove(pending): note="Снимок защищён"
				elif active=="echo" and entry.get("temporary",false):
					if ports.timeline_action(pending,true):
						if is_instance_valid(h) and h.visible and h.surface==self: h.close()
						return
					note="Действие уже недоступно"
				elif pending==entry.id and entry.get("new_slot",-1)>=0:
					var vacant:int=entry.new_slot
					if ports.current_scope() and S.inspect(vacant).state=="empty" and vacant!=S.active and h.game.world.save_world():
						h.load_slot(vacant,true)
						return
					note="Свободный слот изменился"
				elif pending==entry.id and entry.get("confirm","")!="":
					var options:Array=ports.model.actions.get(pending,[])
					if options.size()==1:
						send(options[0],pending,true)
						pending=""
						h.close()
						return
				else: send("restore",pending,true)
				pending=""
			"cancel": pending=""
	rebuild()

func send(kind:String,target:String,confirmed:=false)->bool:
	var result:=ports.request(kind,target,{},confirmed)
	note={"accepted":"Запрос принят","rejected":"Действие отклонено","unavailable":"Сейчас недоступно","loading":"Запрос обрабатывается"}[result.status]
	ports.refresh(h)
	return result.status=="accepted"

func back():
	note=""
	if pending!="":
		pending=""
		rebuild()
		return
	if active=="lens": lens.stop()
	page_index=0
	super()

func suspend():
	super()
	epoch+=1
	busy=false
	show()
	if active=="lens": back()

func dispose():
	epoch+=1
	lens.stop()
	super()

func _exit_tree():
	epoch+=1
	lens.stop()
