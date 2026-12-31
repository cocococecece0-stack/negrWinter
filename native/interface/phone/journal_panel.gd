extends RefCounted
## Projection of real PhoneOS contacts and CausalLedger copies. No UI command
## authority, no fictitious seams/portraits or recomputed relationship values.
const T=preload("../theme/graphite.gd")
const P=preload("ports.gd")
const TAB:={"contacts":"Контакты","events":"Хронология","seams":"Швы","archive":"Архив"}
const KIND:={"impact":"Повреждение","front":"Погода","closure":"Перекрытие","delay":"Задержка","order":"Заявка",
	"witness":"Свидетельство","report":"Сводка","choice":"Решение","trust":"Доверие","balance":"Расчёт","item":"Предмет","repair":"Ремонт"}
var selected_contact:=""
var selected_event:=""
var contact_page:=0
var event_page:=0
var contacts:Array=[]
var displayed:Array=[]
var chronology:Array=[]
var archive:Array=[]
var seam_options:Array=[]
var live:Dictionary={}
var selected:Dictionary={}
var generation:=""
var echo_count:=0

func reset_tab():
	event_page=0
	selected_event=""

func visible_event(e:Dictionary,region:String)->bool:
	# A personal game journal is not a debug console for private background
	# events in other cities. Keep public, witnessed/local known events and
	# personal choices, not unseen NPC records.
	if e.get("visibility")=="private": return false
	return e.get("visibility")=="public" or e.get("region_id")==region or "player" in e.get("participants",[]) or str(e.get("target_ref","")).begins_with("life.")

func read(s):
	contacts.clear()
	var used:={}
	for row in s.ports.library(s.h,"contacts"):
		if not row is Dictionary or not row.has("id") or str(row.get("body","")).begins_with("Познакомиться"): continue
		var id:String=str(row.id)
		if id.is_empty() or used.has(id): continue
		used[id]=true
		contacts.append(row.duplicate(true))
	if not contacts.is_empty() and not contacts.any(func(v):return v.id==selected_contact):
		selected_contact=contacts[0].id
	chronology.clear()
	archive.clear()
	seam_options.clear()
	live.clear()
	generation=""
	echo_count=0
	var ledger=s.ports.ledger
	if not is_instance_valid(ledger) or not s.ports.current_scope() or not ledger.db: return
	var db=ledger.db
	generation=str(db.generation)
	echo_count=db.archive.size()
	# Scan the bounded authoritative ledger in reverse, filtering BEFORE
	# applying the visible-row cap. A burst of private background events
	# must not evict the player's public or personal history from the journal.
	var known:Dictionary={}
	for i in range(db.events.size()-1,-1,-1):
		var row:Dictionary=db.events[i]
		if not visible_event(row,s.ports.scope.region_id): continue
		chronology.append(row.duplicate(true))
		known[row.event_id]=true
		if db.effective.has(row.event_id): live[row.event_id]=true
		if chronology.size()>=120:break
	for i in range(db.archive.size()-1,-1,-1):
		var memory:Dictionary=db.archive[i].duplicate(true)
		memory.status="archived"
		archive.append(memory)
		# Compaction may retire the original event. Its harvested record
		# stays real; label it as archived, not an invented active/undone row.
		if not known.has(memory.event_id): chronology.append(memory.duplicate(true))
	chronology.sort_custom(func(a,b):
		if a.tick!=b.tick:return a.tick>b.tick
		return int(a.get("seq",0))>int(b.get("seq",0)))
	# No geographic time-seam registry currently exposed. These are the
	# actual read-only echo options, not invented map coordinates or counts.
	if ledger.has_method("echo_options"):
		for option in ledger.echo_options():
			if not option is Dictionary or not option.has("id"):continue
			# The journal may display an option, never invoke or confirm it.
			seam_options.append(option.duplicate(true))

static func when(e:Dictionary)->String:
	var tick:=int(e.get("tick",0))
	return "%02d:%02d"%[posmod(12+floori(tick/1800.),24),floori(posmod(tick,1800)/30.)]

func status(e:Dictionary)->String:
	if e.get("status") in ["undone","archived"]: return "Отменено" if e.status=="undone" else "Эхо · архив"
	return "Активно" if live.has(e.get("event_id","")) else "Не активно"

static func event_title(e:Dictionary)->String:
	return when(e)+" · "+P.LABELS.get(e.get("region_id",""),"Регион")+" · "+KIND.get(e.get("kind",""),"Событие")

func page_buttons(s,r:Rect2,page:int,total:int,prefix:String):
	var count:=maxi(1,total)
	var bw:=68.
	var prev:Button=s.phone_button("journal/"+prefix+"/prev","‹",Rect2(r.position,Vector2(bw,46)))
	prev.disabled=page<=0
	var next:Button=s.phone_button("journal/"+prefix+"/next","›",Rect2(r.end.x-bw,r.position.y,bw,46))
	next.disabled=page>=count-1
	var l:Label=s.text("%d / %d"%[page+1,count],Rect2(r.position+Vector2(bw,0),Vector2(r.size.x-2.*bw,46)),16,T.MUTED)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func build(s):
	read(s)
	var a:Rect2=s.area
	var w:=minf(1480.,a.size.x)
	var ht:=minf(660.,a.size.y)
	var body:=Rect2(a.get_center()-Vector2(w,ht)*.5,Vector2(w,ht))
	var x:=body.position.x
	var y:=body.position.y
	s.rectangle(body,Color("182129ef"),16)
	s.rectangle(Rect2(x+9,y+8,w-18,62),Color("25303ae0"),12)
	s.text("◈  ЛЮДИ И ХРОНОЛОГИЯ",Rect2(x+20,y+8,w*.265,60),20,T.GOLD)
	var tabs_x:=x+w*.275
	var tabs_w:=w*.425
	var tw:=tabs_w/4.
	for i in TAB.size():
		var id:String=TAB.keys()[i]
		s.phone_button("app/"+id,TAB[id],Rect2(tabs_x+i*tw,y+13,tw-4.,50.),s.active==id)
	var badge:Label=s.text("Виток "+("#"+generation if generation!="" else "—")+" · Эхо: "+str(echo_count),Rect2(x+w*.705,y+7,w*.185,63),16,T.GOLD)
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	s.phone_button("back","Назад",Rect2(body.end.x-109,y+13,98,50),false,"back",18)
	var gap:=12.
	var edge:=10.
	var py:=y+80.
	var height:=ht-90.
	var room:=w-2.*edge-2.*gap
	var left:=Rect2(x+edge,py,room*.265,height)
	var center:=Rect2(left.end.x+gap,py,room*.425,height)
	var right:=Rect2(center.end.x+gap,py,room*.31,height)
	for r in [left,center,right]: s.rectangle(r,Color("202a33cf"),12)
	contacts_panel(s,left)
	center_panel(s,center)
	cause_panel(s,right)

func contacts_panel(s,r:Rect2):
	var edge:=9.
	var x:=r.position.x+edge
	var y:=r.position.y+6.
	var w:=r.size.x-2.*edge
	s.text("КОНТАКТЫ  ·  %d"%contacts.size(),Rect2(x,y,w,35),18,T.GOLD)
	var slots:=maxi(1,floori((r.size.y-90.)/78.))
	var total:=maxi(1,ceili(contacts.size()/float(slots)))
	contact_page=clampi(contact_page,0,total-1)
	for i in slots:
		var index:=contact_page*slots+i
		if index>=contacts.size(): break
		var row:Dictionary=contacts[index]
		var b:Button=s.phone_button("journal/contact/"+str(index),str(row.get("title","Контакт")),Rect2(x,y+40+i*78.,w,69.),row.id==selected_contact,"people",23)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text=str(row.get("title",""))+"\n"+str(row.get("body",""))
	if contacts.is_empty():
		s.text("Пока нет записанных встреч.",Rect2(x,y+45,w,88),17,T.MUTED,true)
	page_buttons(s,Rect2(x,r.end.y-55,w,46),contact_page,total,"contacts")

func center_panel(s,r:Rect2):
	var x:=r.position.x+11.
	var y:=r.position.y+7.
	var w:=r.size.x-22.
	var title:String={"contacts":"КОНТАКТ · ЛИЧНАЯ ЗАПИСЬ","events":"ХРОНОЛОГИЯ · ЦЕПОЧКА СОБЫТИЙ","seams":"ОТКЛИКИ ЭХО · ТЕКУЩИЙ РАЙОН","archive":"АРХИВ · СОХРАНЁННЫЕ ВОСПОМИНАНИЯ"}.get(s.active,"ХРОНОЛОГИЯ")
	s.text(title,Rect2(x,y,w,35),17,T.GOLD)
	# Array assignment aliases in GDScript; never clear the source
	# of a previous view during a rebuild/selection.
	displayed=[]
	selected={}
	if s.active=="contacts":
		var row:Dictionary={}
		for c in contacts:
			if c.id==selected_contact:row=c;break
		if row.is_empty():
			s.text("Здесь будут реальные записи о знакомых.",Rect2(x,y+54,w,84),19,T.MUTED,true)
			return
		s.text(str(row.get("title","Контакт")),Rect2(x,y+52,w,42),24,T.PAPER)
		var body:=RichTextLabel.new()
		body.text=str(row.get("body",""))
		body.fit_content=false
		body.scroll_active=true
		body.add_theme_font_size_override("normal_font_size",20)
		body.add_theme_color_override("default_color",T.PAPER)
		s.add_child(body)
		body.position=Vector2(x,y+100)
		body.size=Vector2(w,r.size.y-126.)
		s.scroll_body=body
		return
	var entries:Array=chronology if s.active=="events" else archive if s.active=="archive" else seam_options
	displayed=entries.duplicate()
	if entries.is_empty():
		var note:String="Нет доступных откликов в текущем районе." if s.active=="seams" else "Архив пока пуст." if s.active=="archive" else "Записанных публичных или личных событий пока нет."
		s.text(note,Rect2(x,y+45,w,90),18,T.MUTED,true)
		return
	if s.active!="seams":
		if not entries.any(func(e):return e.get("event_id")==selected_event): selected_event=str(entries[0].event_id)
		for e in entries:
			if e.event_id==selected_event: selected=e;break
	var slots:=maxi(1,floori((r.size.y-93.)/78.))
	var total:=maxi(1,ceili(entries.size()/float(slots)))
	event_page=clampi(event_page,0,total-1)
	for i in slots:
		var index:=event_page*slots+i
		if index>=entries.size(): break
		var e:Dictionary=entries[index]
		var at:=Rect2(x,y+42+i*78.,w,69.)
		if s.active=="seams":
			s.rectangle(at,Color("2b343dbe"),10)
			s.text(str(e.get("title","Отклик Эхо")),Rect2(at.position+Vector2(10,2),Vector2(w-20.,29)),19,T.PAPER)
			s.text(str(e.get("body","")),Rect2(at.position+Vector2(10,30),Vector2(w-20.,35)),15,T.MUTED,true)
			continue
		var undone:bool=e.get("status") in ["undone","archived"]
		var state:=status(e)
		var title_line:=event_title(e)
		var caption:=title_line+"\n"+state+" · "+str(e.get("target_ref",""))
		var bar:Button=s.phone_button("journal/event/"+str(index),caption,at,e.event_id==selected_event)
		bar.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if undone and e.event_id!=selected_event:
			bar.add_theme_stylebox_override("normal",T.box(Color("42392dbf"),Color("d8b46c72"),9,1))
			bar.add_theme_color_override("font_color",T.GOLD)
	page_buttons(s,Rect2(x,r.end.y-55.,w,46),event_page,total,"events")

func cause_panel(s,r:Rect2):
	var x:=r.position.x+10.
	var y:=r.position.y+6.
	var w:=r.size.x-20.
	s.text("ВРЕМЕННЫЕ ШВЫ",Rect2(x,y,w,35),17,T.GOLD)
	s.rectangle(Rect2(x,y+41,w,67),Color("171f27bd"),8)
	s.text("Карта швов не подключена.\nДоступны реальные записи и связи Эхо.",Rect2(x+8,y+43,w-16,59),15,T.MUTED,true)
	s.text("СВЯЗИ ПРИЧИН",Rect2(x,y+114,w,34),17,T.GOLD)
	if selected.is_empty():
		s.text("Выберите событие в хронологии.",Rect2(x,y+151,w,80),17,T.MUTED,true)
		return
	s.rectangle(Rect2(x,y+153,w,76),Color("453a289a"),9)
	s.text(str(selected.get("event_id","")),Rect2(x+9,y+154,w-18,32),21,T.GOLD)
	s.text(status(selected)+" · "+KIND.get(selected.get("kind",""),"Событие"),Rect2(x+9,y+188,w-18,35),15,T.PAPER)
	var ids:Array=selected.get("causes",[])
	if ids.is_empty():
		s.text("Прямых причин в записи нет.",Rect2(x,y+237,w,56),16,T.MUTED,true)
		return
	var count:=mini(ids.size(),maxi(1,floori((r.end.y-y-244.)/48.)))
	for i in count:
		var id:String=str(ids[i])
		var row_y:=y+238+i*48.
		s.rectangle(Rect2(x+2,row_y+13,8,21),Color("d8b46c99"),2)
		var detail:=""
		for e in chronology:
			if e.event_id==id:
				detail=KIND.get(e.kind,"Событие")+" · "+P.LABELS.get(e.region_id,"Регион")
				break
		s.text(id,Rect2(x+18,row_y,w-18,25),17,T.PAPER)
		s.text(detail if detail!="" else "Ссылка на запись",Rect2(x+18,row_y+24,w-18,22),14,T.MUTED)
	if ids.size()>count: s.text("Ещё причин: %d"%(ids.size()-count),Rect2(x,r.end.y-38,w,30),14,T.GOLD)

func choose(s,id:String):
	var part:=id.get_slice("/",1)
	var arg:=id.get_slice("/",2)
	match part:
		"contact":
			if arg.is_valid_int() and int(arg)>=0 and int(arg)<contacts.size():
				selected_contact=contacts[int(arg)].id
				s.active="contacts"
				reset_tab()
				# Keep selected contact after resetting a different tab.
		"event":
			if arg.is_valid_int() and int(arg)>=0 and int(arg)<displayed.size():
				selected_event=str(displayed[int(arg)].get("event_id",""))
		"contacts":contact_page+=1 if arg=="next" else -1
		"events":event_page+=1 if arg=="next" else -1
	s.rebuild()
