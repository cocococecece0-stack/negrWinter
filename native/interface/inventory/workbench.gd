extends "../theme/sheet.gd"
## The inventory is a presentation of the shipping UI and causal ports.
## A selection, viewport or pinned badge cannot grant ownership.
const P=preload("../phone/ports.gd")
const Art=preload("art.gd")
const Preview=preload("preview.gd")
const TABS:={"pocket":"При себе","clues":"Улики и письма","clothing":"Одежда и скины","trunk":"Багажник"}
const OPS:={"use":"Использовать","equip":"Надеть","read":"Прочитать","inspect":"Изучить","select":"Выбрать"}
const EMPTY:={
	"pocket":"Найденные и полученные вещи появятся здесь.",
	"clues":"Найденные письма и улики будут собраны здесь.",
	"clothing":"Откройте примерку текущего Курьера и действующий каталог одежды.",
	"trunk":"Откройте осмотр находящегося рядом автомобиля. Записи груза доступны отдельно."
}
var ports:=P.new()
var stream:Array=[]
var entry:Dictionary={}
var selected:=""
var first:=0
var slots:=8
var preview
var detail:RichTextLabel
var drag_index:=-1
var drag_info:=-1
var deck_pointer:=-1
var deck_accum:=0.
var mouse_turn:=false
var pending:=""
var pending_id:=""
var notice:=""
var turn:=Vector2(-.58,-.12)
var enlarged:=false
var anchor_id:=""
var anchor_question:=""
var action:=""
var inspect_rect:=Rect2()
var cards_rect:=Rect2()
var last_scope:={}

func mount(hub,initial:String):
	ports.refresh(hub)
	last_scope=ports.scope.duplicate()
	if ports.ledger and ports.ledger.has_signal("rewind_started"):ports.ledger.connect("rewind_started",on_rewind)
	# With nothing in hand, open an actual known clue rather than inventing
	# starter items in the pocket. The tabs always remain available.
	var initial_tab:="clues" if ports.library(hub,"pocket").is_empty() and not ports.library(hub,"clues").is_empty() else "pocket"
	super(hub,initial_tab)

func on_rewind(_transaction):
	if is_inside_tree() and h.surface==self:
		pending=""
		h.close()

func plate(rect:Rect2,bg:Color,border:Color,radius:=9,line:=1):
	var pane:=Panel.new()
	pane.mouse_filter=MOUSE_FILTER_IGNORE
	pane.add_theme_stylebox_override("panel",T.box(bg,border,radius,line))
	add_child(pane)
	pane.position=rect.position
	pane.size=rect.size

func fit(copy:String,r:Rect2,px:int,tone:Color=T.PAPER,center:=false)->Label:
	var line:=text(copy,r,px,tone)
	var font:=line.get_theme_font("font")
	while px>12 and font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-2.:
		px-=1
	line.add_theme_font_size_override("font_size",px)
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	return line

func button(id:String,title:String,r:Rect2,chosen:=false,enabled:=true)->Button:
	var b:=btn(id,title,r,chosen,enabled)
	b.custom_minimum_size.y=minf(54.,r.size.y)
	b.size=r.size
	var font:=b.get_theme_font("font")
	var px:int=21+O.values.text_scale
	while px>13 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-26.:px-=1
	b.add_theme_font_size_override("font_size",px)
	for key in ["normal","hover","pressed","hover_pressed"]:
		b.add_theme_stylebox_override(key,T.box(Color("544838dd") if chosen else Color("263139e8"),T.GOLD if chosen else Color("97a3ab59"),8,2 if chosen else 1))
		b.add_theme_color_override("font_color" if key=="normal" else "font_"+key+"_color",T.GOLD if chosen else T.PAPER)
	return b

func update_selection():
	stream=ports.library(h,active)
	var index:=0
	for i in stream.size():
		if stream[i].id==selected:
			index=i
			break
	entry=stream[index] if not stream.is_empty() else {}
	selected=entry.get("id","")
	first=clampi(first,0,maxi(0,2*ceili(float(stream.size()-slots)/2.)))
	if not stream.is_empty() and (index<first or index>=first+slots):first=clampi(floori(float(index)/2.)*2,0,maxi(0,2*ceili(float(stream.size()-slots)/2.)))
	anchor_id=""
	anchor_question=""
	action=""
	if entry.is_empty():return
	for kind in OPS:
		if ports.offers(kind,selected):
			action=kind
			break
	var gift:=Art.gift_id(entry)
	if gift=="" or entry.get("pinned",false) or not ports.current_scope():return
	if is_instance_valid(ports.ledger) and ports.ledger.has_method("echo_options"):
		for available in ports.ledger.echo_options():
			if available.get("gift")==("gift."+gift) and str(available.id).begins_with("pin."):
				anchor_id=available.id
				anchor_question=available.get("question","Закрепить в Эхо?")
				break

func build():
	detail=null
	preview=null
	drag_index=-1
	drag_info=-1
	deck_pointer=-1
	deck_accum=0.
	mouse_turn=false
	h.background.color=Color("0b141ce0")
	var r:=area.grow(-6)
	var x:=r.position.x
	var y:=r.position.y
	var w:=r.size.x
	var heading_h:=54.
	fit("ИНВЕНТАРЬ И УЛИКИ",Rect2(x,y,w*.61,heading_h),36+2*O.values.text_scale)
	# Expose only capacity/balance if supplied by the owner. The current
	# version exposes no wallet or capacity; report a count of real entries.
	var stats:="Записей: %d"%ports.library(h,active).size()
	if not ports.model.is_empty():
		stats="Предметы: %d"%ports.records("pocket").size()
		if ports.model.has("capacity") and ports.model.has("used"):
			stats+="   %s / %s"%[ports.model.used,ports.model.capacity]
		if ports.model.has("balance"):stats+="   ·   %s"%ports.model.balance
	fit(stats,Rect2(r.end.x-342,y+1,196,heading_h),18,T.MUTED,true)
	button("back","‹   Назад",Rect2(r.end.x-139,y+3,139,51))
	var tab_y:=y+heading_h+7.
	var tab_w:=(w-3.*9.)/4.
	for i in TABS.size():
		var key:String=TABS.keys()[i]
		var t:=Rect2(x+i*(tab_w+9.),tab_y,tab_w,54.)
		button("app/"+key,TABS[key].to_upper(),t,active==key)
		if active==key:plate(Rect2(t.position.x+11,t.end.y-3,t.size.x-22,3),T.GOLD,T.GOLD,1,0)
	plate(Rect2(x,tab_y+61,w,1),Color("e4dbbd36"),Color.TRANSPARENT,0,0)
	var foot_y:=r.end.y-44.
	var body:=Rect2(x,tab_y+75,w,foot_y-tab_y-88.)
	var col:=floorf(body.size.x*.307)
	var left:=Rect2(body.position,Vector2(col,body.size.y))
	var right:=Rect2(body.end.x-col,body.position.y,col,body.size.y)
	var center:=Rect2(left.end.x+17.,body.position.y,right.position.x-left.end.x-34.,body.size.y)
	var row_count:=clampi(floori((left.size.y-48.)/96.),2,4)
	slots=row_count*2
	update_selection()
	cards_rect=Rect2(left.position,Vector2(left.size.x,left.size.y-44.))
	var cell:=Vector2((left.size.x-12.)*.5,(cards_rect.size.y-(row_count-1)*9.)/row_count)
	if stream.is_empty():
		plate(cards_rect,Color("1a252ec9"),Color("a0adb440"),10)
		var no_art:=TextureRect.new()
		no_art.mouse_filter=MOUSE_FILTER_IGNORE
		no_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		no_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		no_art.texture=Art.icon(active if active in ["trunk","clothing"] else "letter")
		add_child(no_art)
		no_art.position=cards_rect.get_center()-Vector2(54,80)
		no_art.size=Vector2(108,88)
		var empty_label:=text("Нет записей",Rect2(cards_rect.position.x+14,cards_rect.get_center().y+17,cards_rect.size.x-28,49),24,T.MUTED,true)
		empty_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	else:
		for i in range(first,mini(stream.size(),first+slots)):
			var idx:=i-first
			var item:Dictionary=stream[i]
			var tile:=Rect2(left.position+Vector2(idx%2*(cell.x+12.),floori(idx/2.)*(cell.y+9.)),cell)
			card(tile,item,i)
		if stream.size()>slots:
			button("prev","‹",Rect2(left.position.x,left.end.y-40,50,40),false,first>0)
			button("next","›",Rect2(left.end.x-50,left.end.y-40,50,40),false,first+slots<stream.size())
		fit("%d–%d из %d"%[first+1,mini(first+slots,stream.size()),stream.size()],Rect2(left.position.x+54,left.end.y-40,left.size.x-108.,40),17,T.MUTED,true)
	inspect_rect=center
	plate(center,Color("161d24b8"),Color("9bb1be23"),12)
	if entry:
		preview=Preview.new()
		add_child(preview)
		preview.turn=turn
		preview.make(center.grow(-11).grow_individual(0,0,0,-42))
		preview.select(Art.motif(entry,active))
		fit("ОБРАЗ ПРЕДМЕТА",Rect2(center.position+Vector2(14,4),Vector2(center.size.x-28,29)),15,T.GOLD,true)
		fit("Проведите для поворота",Rect2(center.position.x+8,center.end.y-46,center.size.x-16,38),18,T.MUTED,true)
	else:
		fit("МЕСТО ДЛЯ ОСМОТРА",Rect2(center.position.x+10,center.get_center().y-24,center.size.x-20,48),23,T.MUTED,true)
	inspector(right)
	plate(Rect2(x,foot_y-4,w,1),Color("e4dbbd36"),Color.TRANSPARENT,0,0)
	var mobile:bool=OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	fit("Коснитесь карточки • Смахните модель • Кнопки действий" if mobile else "Esc  Назад    ·    A / D  Вкладки    ·    R  Поворот    ·    F  Использовать    ·    E  Детали",Rect2(x,foot_y,w,42),18,T.MUTED,true)

func card(r:Rect2,row:Dictionary,index:int):
	var chosen:bool=row.id==selected
	var b:=button("item/"+str(index),"",r,chosen)
	b.accessibility_name=Art.title(row)
	var image:=TextureRect.new()
	image.mouse_filter=MOUSE_FILTER_IGNORE
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture=Art.icon(Art.motif(row,active))
	add_child(image)
	image.position=r.position+Vector2(7,3)
	image.size=Vector2(r.size.x-14,maxf(38.,r.size.y-35.))
	var strip:=Rect2(r.position.x+3,r.end.y-31,r.size.x-6,28)
	plate(strip,Color("10171cda"),Color.TRANSPARENT,4,0)
	fit(Art.title(row),strip.grow(-3),18,T.PAPER,true)
	if row.get("pinned",false) or row.get("chrono_persistent")==true:
		fit("●",Rect2(r.end.x-35,r.position.y+3,29,22),17,T.GOLD,true)
	elif row.has("count"):
		fit("×%s"%row.count,Rect2(r.end.x-42,r.position.y+3,37,22),16,T.PAPER,true)

func inspector(r:Rect2):
	plate(r,Color("18232deb"),Color("b8a27887"),9,1)
	var body:=r.grow(-13)
	var header:=body.position
	var label_text:="Нет выбранного предмета" if entry.is_empty() else Art.title(entry)
	var heading:=text(label_text.to_upper(),Rect2(header,Vector2(body.size.x,57)),24,T.PAPER,true)
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	plate(Rect2(header.x,header.y+59,body.size.x,1),Color("d8b46c67"),Color.TRANSPARENT,0,0)
	var tag:="Выберите запись"
	if entry:
		tag="ХРОНО-ПОСТОЯННЫЙ\nСохраняется при Откате" if entry.get("pinned",false) or entry.get("chrono_persistent")==true else "Текущий виток • "+TABS[active]
	var badge:=text(tag,Rect2(header+Vector2(0,63),Vector2(body.size.x,53)),17,T.GOLD,true)
	badge.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	badge.max_lines_visible=2
	var shortcut:=active in ["clothing","trunk"]
	var buttons_height:=158. if entry else (61. if shortcut else 4.)
	var words:String=EMPTY[active] if entry.is_empty() else str(entry.get("body",""))
	if entry.is_empty() and active=="trunk" and ports.model.get("near_trunk",false):words="В багажнике нет вещей."
	if entry and Art.gift_id(entry)!="":words=str(entry.title)+"\n\n"+words
	if enlarged and entry:words+="\n\n"+("Закреплённая запись." if entry.get("pinned",false) or entry.get("chrono_persistent")==true else "Не закреплено в Эхо.")+"\n"+P.LABELS.get(ports.scope.region_id,"")
	if notice!="":words=notice+"\n\n"+words
	if pending!="":words=(anchor_question if pending=="anchor" else str(entry.get("confirm","Подтвердить действие?")))+"\n\n"+words
	detail=RichTextLabel.new()
	detail.bbcode_enabled=false
	detail.scroll_active=true
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("normal_font_size",19+2*O.values.text_scale)
	detail.add_theme_color_override("default_color",T.MUTED)
	add_child(detail)
	detail.position=header+Vector2(0,121)
	detail.size=Vector2(body.size.x,maxf(35.,body.size.y-121-buttons_height))
	detail.text=words
	if entry.is_empty():
		if shortcut:
			button("equipment/"+active,"Открыть гардероб" if active=="clothing" else "Открыть гараж",Rect2(body.position.x,body.end.y-52,body.size.x,52),true)
		return
	if pending!="":
		button("cancel","Отмена",Rect2(body.position.x,body.end.y-102,body.size.x,47))
		button("confirm","Подтвердить",Rect2(body.position.x,body.end.y-49,body.size.x,49),true)
	else:
		plate(Rect2(body.position.x,body.end.y-158,body.size.x,1),Color("d8b46c67"),Color.TRANSPARENT,0,0)
		button("use",OPS.get(action,"Использовать · недоступно"),Rect2(body.position.x,body.end.y-151,body.size.x,45),false,action!="")
		var anchor_text:="Закрепить в Эхо"
		if entry.get("pinned",false) or entry.get("chrono_persistent")==true:anchor_text="Уже закреплено"
		elif anchor_id=="":anchor_text="Закрепление недоступно"
		button("anchor",anchor_text,Rect2(body.position.x,body.end.y-99,body.size.x,45),false,anchor_id!="")
		button("inspect","Свернуть детали" if enlarged else "Изучить детали",Rect2(body.position.x,body.end.y-47,body.size.x,47),enlarged)

func switch_tab(tab:String):
	if not TABS.has(tab):return
	active=tab
	first=0
	selected=""
	notice=""
	pending=""
	enlarged=false
	turn=Vector2(-.58,-.12)
	ports.refresh(h)
	rebuild()

func send(kind:String,target:String,confirmed:=false):
	var result:=ports.request(kind,target,{},confirmed)
	notice={"accepted":"Запрос принят","rejected":"Действие отклонено","unavailable":"Сейчас недоступно","loading":"Запрос обрабатывается"}.get(result.status,"Действие недоступно")
	ports.refresh(h)

func choose(id:String):
	if id=="back": back();return
	if id.begins_with("equipment/"):
		h.go("wardrobe" if id.ends_with("clothing") else "garage")
		return
	if id.begins_with("app/"):
		switch_tab(id.substr(4))
		return
	if not ports.current_scope() and not ports.scope.get("timeline_id","").is_empty():
		h.close()
		return
	if id.begins_with("item/"):
		var i:=int(id.substr(5))
		if i>=0 and i<stream.size():
			selected=stream[i].id
			turn=Vector2(-.58,-.12)
			notice=""
			pending=""
			enlarged=false
	elif id in ["prev","next"]:
		first=clampi(first+(slots if id=="next" else -slots),0,maxi(0,2*ceili(float(stream.size()-slots)/2.)))
		if first<stream.size():selected=stream[first].id
		pending=""
	elif id=="inspect":
		enlarged=not enlarged
	elif id=="anchor" and anchor_id!="":
		pending="anchor"
		pending_id=anchor_id
	elif id=="use" and action!="":
		if entry.get("confirm","")!="":
			pending=action
			pending_id=selected
		else:send(action,selected)
	elif id=="confirm" and pending!="":
		var op:=pending
		var target:=pending_id
		pending=""
		if op=="anchor" and target==anchor_id:
			var ok:=ports.timeline_action(target,true)
			if not is_inside_tree():return
			notice="Предмет закреплён в Эхо" if ok else "Закрепление уже недоступно"
			ports.refresh(h)
		elif target==selected and op==action: send(op,target,true)
	elif id=="cancel":
		pending=""
	rebuild()

func back():
	if pending!="":
		pending=""
		rebuild()
	else: super()

func rotate(delta:Vector2):
	if is_instance_valid(preview):
		preview.rotate_by(delta)
		turn=preview.turn

func handle(e:InputEvent)->bool:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_A,KEY_D]:
			switch_tab(TABS.keys()[posmod(TABS.keys().find(active)+(1 if e.keycode==KEY_D else -1),TABS.size())])
			return true
		if e.keycode==KEY_R:rotate(Vector2(26,0));return true
		if e.keycode in [KEY_E,KEY_F,KEY_X]:
			var action_key:String={KEY_E:"inspect",KEY_F:"use",KEY_X:"anchor"}[e.keycode]
			activate(action_key)
			return true
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled:
			if stream.size()>slots and cards_rect.has_point(e.position):
				deck_pointer=e.index
				deck_accum=0.
			if inspect_rect.has_point(e.position):
				if drag_index<0:drag_index=e.index
				return true
			if is_instance_valid(detail) and detail.get_global_rect().has_point(e.position):
				if drag_info<0:drag_info=e.index
				return true
		else:
			if e.index==deck_pointer:
				deck_pointer=-1
				if absf(deck_accum)>38.:
					fingers.erase(e.index)
					choose("next" if deck_accum<0. else "prev")
					return true
			if e.index==drag_index:drag_index=-1;return true
			if e.index==drag_info:drag_info=-1;return true
	elif e is InputEventScreenDrag:
		if e.index==deck_pointer:
			deck_accum+=e.relative.y
			return super(e)
		if e.index==drag_index:rotate(e.relative);return true
		if e.index==drag_info:
			if is_instance_valid(detail):detail.get_v_scroll_bar().value-=e.relative.y
			return true
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed and inspect_rect.has_point(e.position):mouse_turn=true;return true
			if not e.pressed and mouse_turn:mouse_turn=false;return true
		if e.pressed and cards_rect.has_point(e.position) and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			choose("prev" if e.button_index==MOUSE_BUTTON_WHEEL_UP else "next")
			return true
	elif e is InputEventMouseMotion and mouse_turn:
		rotate(e.relative)
		return true
	return super(e)

func suspend():
	super()
	drag_index=-1
	drag_info=-1
	deck_pointer=-1
	deck_accum=0.
	mouse_turn=false
