extends "../theme/sheet.gd"
const SECTIONS:={"general":"Общее","controls":"Управление","picture":"Графика","sound":"Звук","world_ops":"Мир и Откат"}
const AREA:={"general":["text_scale","contrast","subtitle","calm","flashes","haptic","heading","dnd"],
	"controls":["camera_sense","aim_sense","button_scale","opacity","assist","invert","autosprint","left","x","y","analog","layout","sway","hold"],
	"picture":["quality","range","fps","shadow","render","atmosphere"],
	"sound":["audio","music","effects","voices","radio"]}
const RAILS:=[["camera_sense","Обзор",0,100],["aim_sense","Прицел",0,100],["button_scale","Размер кнопок",90,110],["opacity","Непрозрачность",20,100]]
var saved:={}
var draft:={}
var status:=""
var preview:=false
var confirm:=""
var destination:=""
var main:=Rect2()
var left:float
var actor
var panel_source
var previous_scale:=1.
var bind_active:=false
const SECTION_ICON:={"general":"settings","controls":"controls","picture":"picture","sound":"access","world_ops":"time"}

func mount(hub,initial:String):
	saved=O.values.duplicate()
	draft=saved.duplicate()
	previous_scale=hub.get_viewport().scaling_3d_scale
	panel_source=hub.host if hub.field else hub.host.touch
	super.mount(hub,initial)

func build():
	self_modulate.a=draft.opacity*.01 if preview else 1.
	h.background.color=Color.TRANSPARENT if preview else Color("101216c9")
	var x:=area.position.x
	var y:=area.position.y
	var w:=area.size.x
	var height:=area.size.y
	left=clampf(w*.235,226.,325.)
	main=Rect2(x+left+28,y+78,w-left-30,height-166)
	if confirm!="":
		var r:=Rect2(area.get_center()-Vector2(353,129),Vector2(706,258))
		rectangle(r,T.INK)
		var dirty:=confirm=="discard"
		text("Сохранить изменения?" if dirty else "Подтвердить действие",Rect2(r.position+Vector2(27,16),Vector2(650,50)),26,T.GOLD)
		text("Без сохранения вернутся предыдущие значения." if dirty else confirm,Rect2(r.position+Vector2(27,74),Vector2(650,78)),20,T.PAPER,true)
		for i in (3 if dirty else 2):
			btn(["accept","discard","stay"][i] if dirty else ["keep","danger"][i],["Сохранить","Не сохранять","Отмена"][i] if dirty else ["Отмена","Подтвердить"][i],Rect2(r.position.x+23+i*221,r.end.y-82,211,60),i==0)
		return
	if preview:
		left=w*.55
		main=Rect2(x+left+24,y+82,w-left-50,height-174)
		rectangle(Rect2(x+left,y,w-left,height),Color("16181bfa"))
		text("Предпросмотр HUD",Rect2(main.position.x,y+8,main.size.x-138,63),25)
		btn("preview","Назад",Rect2(main.end.x-120,y+12,120,54))
	else:
		var header:=btn("resume","Продолжить" if h.root_page!="title" else "В меню",Rect2(area.end.x-214,y,214,62),true)
		mark(header,"back",23)
		text("negrWinter",Rect2(x+4,y-2,left-6,38),27,T.PAPER)
		text("Ч А С   П Р И Л И В А",Rect2(x+5,y+32,left-8,27),14,T.GOLD)
		text("Настройки  /  "+SECTIONS.get(active,"Общее"),Rect2(main.position.x,y,main.size.x-225,62),29)
		var rh:=minf(79.,(height-190.)/5.)
		var index:=0
		for key in SECTIONS:
			var entry:=btn(key,SECTIONS[key],Rect2(x,y+91+index*rh,left,rh-8.),active==key)
			entry.alignment=HORIZONTAL_ALIGNMENT_LEFT
			mark(entry,SECTION_ICON[key],27)
			index+=1
		btn("back","Назад",Rect2(x,area.end.y-65,left,60))
	match active:
		"controls": controls()
		"sound": audio()
		"picture": graphics()
		"world_ops": world_ops()
		_: general()
	if active!="world_ops":
		var cell:=(main.size.x-20.)/3.
		for i in 3:
			btn(["undo","reset","apply"][i],["Вернуть","Сбросить","Применить"][i],Rect2(main.position.x+i*(cell+10.),area.end.y-65,cell,60),i==2)
	message=text(status,Rect2(main.position.x,main.end.y-23,main.size.x,34),16,T.GOLD)
	if not preview:
		draw_separator()
	else: queue_redraw()

func draw_separator():
	var r:=ColorRect.new()
	r.color=Color("d8b46c48")
	r.mouse_filter=MOUSE_FILTER_IGNORE
	r.position=Vector2(main.position.x-15,area.position.y+4)
	r.size=Vector2(1,area.size.y-9)
	add_child(r)

func controls():
	var length:=minf(66.,(main.size.y-205.)/4.)
	for i in 4:
		var spec:Array=RAILS[i]
		slider(spec[0],spec[1],draft[spec[0]],spec[2],spec[3],Rect2(main.position.x,main.position.y+i*length,main.size.x,length))
	var y:=main.position.y+4.*length+8
	var col:=(main.size.x-16.)/3.
	if preview:
		text("Изменения видны только в примере.\nКасания не передаются герою.",Rect2(main.position.x,y+28,main.size.x,86),18,T.MUTED,true)
		return
	for i in 3:
		btn("assist"+str(i),["Прицел выкл.","Помощь","Полный"][i],Rect2(main.position.x+i*(col+8),y,col,55),i==draft.assist)
	for i in 3:
		var k:String=["invert","autosprint","left"][i]
		btn(k,["Инверсия Y","Автобег","Левша"][i]+flag(k),Rect2(main.position.x+i*(col+8),y+62,col,55),draft[k]!=0)
	btn("preview","Предпросмотр HUD",Rect2(main.position.x,y+124,col*2+8,55),true)
	btn("analog","Руль"+flag("analog"),Rect2(main.position.x+2*(col+8),y+124,col,55))

func flag(key:String) -> String:
	return "  ·  вкл" if draft[key] else "  ·  выкл"

func general():
	var names:=["Шрифт","Контраст","Субтитры","Меньше движения","Меньше вспышек","Вибрация","По курсу","Не беспокоить"]
	var w:=(main.size.x-14.)*.5
	var rh:=minf(92.,(main.size.y-44.)/4.)
	for i in 8:
		var k:String=AREA.general[i]
		var val:String=["Обычный","Крупнее","Крупный"][draft[k]] if k in ["text_scale","subtitle"] else flag(k)
		var supported:bool=k!="flashes" and (k!="haptic" or OS.has_feature("mobile"))
		btn(k,names[i]+("  ·  " if k in ["text_scale","subtitle"] else "")+(val if supported else "  ·  недоступно"),Rect2(main.position.x+i%2*(w+14),main.position.y+floori(i/2.)*rh,w,rh-11.),false,supported)

func graphics():
	var fwd:=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("mobile")
	var q:int=draft.quality
	if q<0: q=preload("../../morozov_visual_profile.gd").selected() if h.field else h.game.quality
	var values:=["Баланс","PC Ultra" if fwd else "Mobile High","Низкий"]
	var card_values:=[values[q],"%d %%"%draft.range,["Авто","30 кадр/с","60 кадр/с","120 кадр/с"][draft.fps],["По профилю","Выкл.","Вкл."][draft.shadow],"%d %%"%roundi(O.RES[draft.render]*100),"Вкл." if draft.atmosphere else "Выкл."]
	var w:=(main.size.x-13.)*.5
	var rh:=(main.size.y-45.)/3.
	for i in 6:
		var k:String=AREA.picture[i]
		var line:String=["Профиль","Дальность теней","Лимит кадров","Тени","Масштаб рендера","Видимые осадки"][i]
		var bounds:=Rect2(main.position.x+i%2*(w+13),main.position.y+floori(i/2.)*rh,w,rh-12.)
		var item:=btn(k,"",bounds,i==0,true)
		item.tooltip_text=line+": "+str(card_values[i])
		item.accessibility_name=item.tooltip_text
		var icon_name:String=["picture","frames","time","shadows","res","wind"][i]
		var glyph:=TextureRect.new()
		glyph.texture=preload("../symbols.gd").get_icon(icon_name)
		glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.mouse_filter=MOUSE_FILTER_IGNORE
		glyph.modulate=T.GOLD
		item.add_child(glyph)
		glyph.position=Vector2(18,16)
		glyph.size=Vector2(32,32)
		var name_line:=T.label(item,line,18,T.MUTED)
		name_line.position=Vector2(62,11)
		name_line.size=Vector2(w-76,35)
		var read:=T.label(item,str(card_values[i]),25,T.PAPER)
		read.position=Vector2(62,minf(47.,(rh-12.)*.43))
		read.size=Vector2(w-76,maxf(28.,minf(44.,(rh-12.)*.40)))
	text("Показ осадков меняет только картинку, не погоду мира.",Rect2(main.position.x,main.end.y-55,main.size.x,29),16,T.MUTED)

func audio():
	var rh:=minf(75.,(main.size.y-48.)/5.)
	for i in 5:
		var k:String=AREA.sound[i]
		var line:String=["Общая громкость","Музыка","Эффекты","Голоса","Радио"][i]
		var box:=Rect2(main.position.x,main.position.y+i*rh,main.size.x,rh)
		if i==0 or AudioServer.get_bus_index(k.capitalize())>0:
			slider(k,line,draft[k]*25 if i==0 else draft[k],0,100,box)
			if i==0: rails[k].step=25
		else: btn(k,line+"   ·   Канал недоступен",box.grow(-4.),false,false)

func world_ops():
	var copy:=["Сохранить точку","Вернуться к контрольной точке","Откатить сектор","Эхо   ·   Только просмотр","Макро-Откат   ·   Не подключён"]
	var rh:=minf(78.,(main.size.y-42.)/5.)
	for i in 5:
		btn(["checkpoint","restore","sector","echo","macro"][i],copy[i],Rect2(main.position.x,main.position.y+i*rh,main.size.x,rh-9.),false,i==3 or (h.field and not h.host.chart.aboard and i<3))
	text("Возврат и Откат требуют подтверждения. Просмотр Эха не меняет мир.",Rect2(main.position.x,main.end.y-62,main.size.x,34),16,T.MUTED)

func _draw():
	if not preview: return
	var region:=Rect2(area.position,Vector2(left-22,area.size.y))
	var d:=float(draft.button_scale)*.01
	var q:=region.position+Vector2(25,20)
	var point:=region.end-Vector2(109,125)
	var origin:=Vector2(region.position.x+139,point.y)
	if draft.left:
		var swap:=point.x
		point.x=origin.x
		origin.x=swap
	var tint:=Color(T.GOLD,.84)
	if not h.field:
		preload("../hud/readout.gd").courier(self,q,h.game,panel_source.radar if panel_source else null)
	else:
		Glass.player(self,q,"Курьер",clampf((h.game.mission.stage+1)/4.,0.,1.),h.host.chart.goal_name,h.host.chart.chapter)
	if region.size.x>600.:
		var map=h.host.chart if h.field else (panel_source.radar if panel_source else null)
		if map: map.draw(self,q+Vector2(489,82),80.,map.eye,map.span)
	Glass.stick(self,origin,94*d,Vector2.ZERO)
	Glass.disc(self,point,115*d,"jump",false,true)
	for at in [origin,point]:
		var box:=Rect2(at-Vector2.ONE*107*d,Vector2.ONE*214*d)
		for i in 4:
			var a:=box.position+box.size*Vector2([0,1,1,0][i],[0,0,1,1][i])
			var b:=box.position+box.size*Vector2([1,1,0,0][i],[0,1,1,0][i])
			draw_dashed_line(a,b,tint,2.,9.)
		Glass.text(self,at-Vector2(125,132),("Движение" if at==origin else "Действие")+"   ·   %d %%"%draft.button_scale,250,18,T.GOLD,true)

func slide(key:String,value:float):
	draft[key]=roundi(value/25.) if key=="audio" else roundi(value)
	if preview:
		self_modulate.a=draft.opacity*.01
		queue_redraw()
	if message: message.text="Есть несохранённые изменения" if draft!=saved else ""

func select(next:String):
	active=next
	rebuild()

func save() -> bool:
	O.values=draft.duplicate()
	if not O.persist():
		O.values=saved.duplicate()
		status="Не удалось записать настройки"
		return false
	saved=draft.duplicate()
	h.apply()
	previous_scale=get_viewport().scaling_3d_scale
	status="Сохранено"
	return true

func undo():
	O.values=saved.duplicate()
	draft=saved.duplicate()
	get_viewport().scaling_3d_scale=previous_scale
	status="Изменения отменены"

func leave(next:String):
	if next=="resume" and h.root_page=="title":
		h.go("title")
		return
	if next=="resume" and h.root_page!="title":
		h.close()
		if h.field and h.host.sheet!="": h.host.close()
	elif next=="back": close()
	else: select(next)

func back():
	if confirm!="":
		confirm=""
		rebuild()
	elif preview:
		preview=false
		rebuild()
	elif active!="general": choose("general")
	else: choose("back")

func choose(key:String):
	status=""
	if key=="back" and (preview or active!="general" or confirm!=""):
		back()
		return
	if key in SECTIONS or key in ["back","resume"]:
		if key==active: return
		if draft!=saved:
			confirm="discard"
			destination=key
			rebuild()
		else: leave(key)
		return
	match key:
		"accept","discard":
			if key=="accept":
				if not save(): rebuild(); return
			else: undo()
			confirm=""
			leave(destination)
			return
		"apply": save()
		"undo": undo()
		"stay","keep": confirm=""
		"reset":
			for k in AREA[active]: draft[k]=O.DEFAULT[k]
			if active=="controls":
				for k in ["x","y","invert","camera_sense"]: O.values[k]=draft[k]
			status="Стандартные значения до применения"
		"preview": preview=not preview
		"checkpoint","restore","sector":
			destination=key
			confirm={"checkpoint":"Заменить контрольную точку текущим состоянием?","restore":"Вернуть состояние предметов к записанной точке?","sector":"Отменить все изменения предметов сектора после контрольной точки?"}[key]
		"danger":
			confirm=""
			if not h.field or h.host.chart.aboard: return
			var field=h.host
			var op:String={"checkpoint":"SAVE","restore":"RESTORE","sector":"SECTOR"}[destination]
			h.close()
			field.choose(op)
			if op!="SAVE": field.choose("YES")
			return
		"echo":
			h.go("echo")
			return
		"range": draft.range=45 if draft.range>=100 else mini(100,draft.range+15)
		"fps": draft.fps=(draft.fps+1)%3
		"quality":
			var q:int=draft.quality
			if q<0: q=preload("../../morozov_visual_profile.gd").selected() if h.field else h.game.quality
			draft.quality=(q+1)%3
		"render":
			draft.render=(draft.render+1)%O.RES.size()
			get_viewport().scaling_3d_scale=previous_scale*O.RES[draft.render]/O.RES[saved.render]
		_:
			if key.begins_with("assist"): draft.assist=key.right(1).to_int()
			elif draft.has(key): draft[key]=(draft[key]+1)%O.maximum(key)
			if key=="invert": O.values.invert=draft.invert
	rebuild()

func dispose():
	undo()
	super.dispose()
