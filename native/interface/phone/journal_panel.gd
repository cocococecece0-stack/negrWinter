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
var people:={}
var displayed:Array=[]
var chronology:Array=[]
var archive:Array=[]
const Book=preload("res://data/living_v4/neighbors.gd")
const Album=preload("album.gd")
const FILTERS={"all":"Все","pinned":"Якоря","lost":"Отмены","people":"Встречи"}
const ACTION={"meet":"Знакомство","invite":"Приглашение","inv":"Приглашение","visit":"Встреча","reply":"Ответ","friends":"Дружба","pair":"Свидание","dinner":"Ужин","home":"Общий дом","child":"Семья","age":"Семейный альбом","call":"Звонок","pause":"Пауза в общении","post":"Сообщение","read":"Прочитано","plan":"Планы","again":"Встреча","evening":"Разговор"}
var index_by_id:={}
var links:={}
var anchors:={}
var filter:="all"
var link_page:=0
var history:Array=[]
var photo_index:=0
var photo_context:={}
var photo_cache:={}
var album_id:=""
var photo_names:=[]
var photo_texture:ImageTexture
var photo_key:=""
var focus_on_entry:=false
var live:Dictionary={}
var selected:Dictionary={}
var generation:=""
var now:=0
var echo_count:=0

func reset_tab():
	history.clear()
	link_page=0
	filter="all"
	photo_index=0
	event_page=0
	selected_event=""

func visible_event(e:Dictionary,region:String)->bool:
	# A personal game journal is not a debug console for private background
	# events in other cities. Keep public, witnessed/local known events and
	# personal choices, not unseen NPC records.
	if e.get("visibility")=="private":
		# Life's own UI choices are private to this slot. Admit only the
		# signed-in scene's known contact and that owner's issued action.
		# No NPC background notes, credits, proof tags or message bodies.
		var ref:String=e.get("target_ref","")
		var who:=ref.get_slice(".",1)
		var fields:Array=e.get("participants",[])
		return e.get("kind")=="choice" and ref.begins_with("life.") and people.has(who) \
			and ACTION.has(ref.get_slice(".",2)) and str(e.get("idempotency_key","")).begins_with("living.") \
			and fields.size()>=2 and str(fields[0]).begins_with("life."+who+".") and fields[1] in P.ALLOWED
	if not e.has("visibility"):return true # harvested by Ledger after the privacy check
	return e.get("visibility")=="public" or e.get("region_id")==region or "player" in e.get("participants",[]) or str(e.get("target_ref","")).begins_with("life.")

func read(s):
	contacts.clear()
	people.clear()
	var used:={}
	for row in s.ports.library(s.h,"contacts"):
		if not row is Dictionary or not row.has("id") or str(row.get("body","")).begins_with("Познакомиться"): continue
		var id:String=str(row.id)
		if id.is_empty() or used.has(id): continue
		if id.begins_with("life.") and not id.ends_with(".contact"): continue
		used[id]=true
		if id.begins_with("life.") and Book.PEOPLE.has(id.get_slice(".",1)):people[id.get_slice(".",1)]=true
		contacts.append(row.duplicate(true))
	if not contacts.is_empty() and not contacts.any(func(v):return v.id==selected_contact):
		selected_contact=contacts[0].id
	chronology.clear()
	archive.clear()
	index_by_id.clear()
	links.clear()
	anchors.clear()
	selected={}
	displayed=[]
	live.clear()
	generation=""
	echo_count=0
	var ledger=s.ports.ledger
	if not is_instance_valid(ledger) or not s.ports.current_scope() or not ledger.db: return
	var db=ledger.db
	generation=str(db.generation)
	now=db.tick
	echo_count=0
	# Scan the bounded authoritative ledger in reverse, filtering BEFORE
	# applying the visible-row cap. A burst of private background events
	# must not evict the player's public or personal history from the journal.
	var known:Dictionary={}
	for i in range(db.events.size()-1,-1,-1):
		var row:Dictionary=db.events[i]
		if not visible_event(row,s.ports.scope.region_id): continue
		var entry:Dictionary={}
		for k in ["event_id","target_ref","region_id","tick","seq","kind","status","mode","timeline_id","amount","duration"]:
			entry[k]=row[k]
		entry.causes=row.causes.duplicate()
		if row.kind in ["order","witness"]:entry.participants=row.participants.duplicate()
		chronology.append(entry)
		known[row.event_id]=true
		if db.effective.has(row.event_id): live[row.event_id]=db.effective[row.event_id]

	for i in range(db.archive.size()-1,-1,-1):
		var memory:Dictionary=db.archive[i].duplicate(true)
		if not visible_event(memory,s.ports.scope.region_id):continue
		memory.status="archived"
		archive.append(memory)
		# Compaction may retire the original event. Its harvested record
		# stays real; label it as archived, not an invented active/undone row.
		if not known.has(memory.event_id): chronology.append(memory.duplicate(true))
	chronology.sort_custom(func(a,b):
		if a.tick!=b.tick:return a.tick>b.tick
		return int(a.get("seq",0))>int(b.get("seq",0)))
	echo_count=archive.size()
	for e in chronology:index_by_id[e.event_id]=e
	for ref in db.anchors:
		var id:String=db.anchors[ref]
		if index_by_id.has(id):anchors[id]=ref
	# Build both directions only through known copies. Do not leak even
	# the identifiers of private or out-of-scope neighbours.
	for e in chronology+archive:
		var safe:=[]
		for id in e.get("causes",[]):
			if not index_by_id.has(id):continue
			safe.append(id)
			if e.get("status")=="archived":continue
			if not links.has(id):links[id]=[]
			links[id].append(e.event_id)
		e.causes=safe

static func when(e:Dictionary)->String:
	var tick:=int(e.get("tick",0))
	return "%02d:%02d"%[posmod(12+floori(tick/1800.),24),floori(posmod(tick,1800)/30.)]

func status(e:Dictionary)->String:
	if anchors.has(e.get("event_id")): return "Якорь"
	if e.get("status") in ["undone","archived"]: return "Отменено" if e.status=="undone" else "Эхо · архив"
	if live.has(e.get("event_id","")):return "Активно"
	if e.get("duration",0)>0 and e.tick+e.duration<=now:return "Завершено"
	return "Нет условий"

static func event_title(e:Dictionary)->String:
	return when(e)+" · "+P.LABELS.get(e.get("region_id",""),"Регион")+" · "+KIND.get(e.get("kind",""),"Событие")

func event_button(s,id:String,caption:String,r:Rect2,chosen:bool)->Button:
	var b:Button=s.phone_button(id,caption,r,chosen)
	var font:=b.get_theme_font("font")
	var px:=clampi(19+int(s.O.values.text_scale)*2,17,22)
	for line in caption.split("\n"):
		while px>12 and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-34:
			px-=1
	b.add_theme_font_size_override("font_size",px)
	b.accessibility_name=caption.replace("\n"," · ")
	return b

func page_buttons(s,r:Rect2,page:int,total:int,prefix:String):
	var count:=maxi(1,total)
	var fast:=count>=6 and r.size.x>=272 and prefix=="events"
	var bw:=48. if fast else 68.
	if fast:
		s.phone_button("journal/jump/first","«",Rect2(r.position,Vector2(bw,46))).disabled=page==0
		s.phone_button("journal/jump/last","»",Rect2(r.end.x-bw,r.position.y,bw,46)).disabled=page>=count-1
		r=r.grow_individual(-bw-4.,0.,-bw-4.,0.)
	var prev:Button=s.phone_button("journal/"+prefix+"/prev","‹",Rect2(r.position,Vector2(bw,46)))
	prev.disabled=page<=0
	var next:Button=s.phone_button("journal/"+prefix+"/next","›",Rect2(r.end.x-bw,r.position.y,bw,46))
	next.disabled=page>=count-1
	var l:Label=s.text("%d / %d"%[page+1,count],Rect2(r.position+Vector2(bw,0),Vector2(r.size.x-2.*bw,46)),16,T.MUTED)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func build(s):
	if s.active=="journal_photo":
		full_photo(s)
		return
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
	if s.active=="seams":
		var graph:=Rect2(center.position,Vector2(right.end.x-center.position.x,height))
		for r in [left,graph]:s.rectangle(r,Color("202a33cf"),12)
		seams(s,left.grow(-10),graph.grow(-14))
		return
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
		var token:=selected_contact.trim_suffix(".contact")
		if token.begins_with("life."):
			var lines:=PackedStringArray()
			var used:={}
			for item in chronology:
				if not live.has(item.event_id) or not item.target_ref.begins_with(token+"."):continue
				var step:String=item.target_ref.get_slice(".",2)
				if used.has(step) or not ACTION.has(step):continue
				used[step]=true
				var line:String=ACTION[step]
				if step=="inv" and item.amount==0:line="Перенос"
				if step=="visit" and item.amount==2:line="Разговор по телефону"
				lines.append("%s   %s  ·  %s"%[when(item),line,P.LABELS.get(item.region_id,"")])
				if lines.size()==6:break
			if lines:body.text+="\n\n"+"\n".join(lines)
		body.fit_content=false
		body.scroll_active=true
		body.add_theme_font_size_override("normal_font_size",20)
		body.add_theme_color_override("default_color",T.PAPER)
		s.add_child(body)
		body.position=Vector2(x,y+100)
		body.size=Vector2(w,r.size.y-126.)
		s.scroll_body=body
		return
	var entries:Array=chronology if s.active=="events" else archive
	displayed=entries.duplicate()
	if entries.is_empty():
		var note:String="Нет доступных откликов в текущем районе." if s.active=="seams" else "Архив пока пуст." if s.active=="archive" else "Записанных публичных или личных событий пока нет."
		s.text(note,Rect2(x,y+45,w,90),18,T.MUTED,true)
		return
	var slots:=maxi(1,floori((r.size.y-93.)/78.))
	var total:=maxi(1,ceili(entries.size()/float(slots)))
	event_page=clampi(event_page,0,total-1)
	var page:=entries.slice(event_page*slots,(event_page+1)*slots)
	if not page.any(func(e):return e.event_id==selected_event):selected_event=page[0].event_id
	for row in page:
		if row.event_id==selected_event:selected=row;break
	for i in slots:
		var index:=event_page*slots+i
		if index>=entries.size(): break
		var e:Dictionary=entries[index]
		var at:=Rect2(x,y+42+i*78.,w,69.)
		var undone:bool=e.get("status") in ["undone","archived"]
		var state:=status(e)
		var title_line:=event_title(e)
		var caption:=title_line+"\n"+state+" · "+subject(e)
		var bar:Button=event_button(s,"journal/event/"+str(index),caption,at,e.event_id==selected_event)
		bar.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if undone and e.event_id!=selected_event:
			bar.add_theme_stylebox_override("normal",T.box(Color("42392dbf"),Color("d8b46c72"),9,1))
			bar.add_theme_color_override("font_color",T.GOLD)
	page_buttons(s,Rect2(x,r.end.y-55.,w,46),event_page,total,"events")

static func subject(e:Dictionary)->String:
	var ref:String=e.get("target_ref","")
	if ref.begins_with("life."):
		var who:String=ref.get_slice(".",1)
		var op:String=ref.get_slice(".",2)
		if Book.PEOPLE.has(who):return Book.PEOPLE[who][0]+" · "+ACTION.get(op,"История")
	return KIND.get(e.get("kind",""),"Запись")+" · "+P.LABELS.get(e.get("region_id",""),"Город")

static func context_line(e:Dictionary)->String:
	var ref:String=e.target_ref
	if ref.begins_with("life."):
		if ref.ends_with(".visit") and e.get("amount")==2:return "По телефону"
		if ref.ends_with(".inv") and e.get("amount")==0:return "Перенос"
		return P.LABELS.get(e.region_id,"")
	if e.kind=="order" and e.get("participants",[]):
		return preload("res://native/core/causal_v4/pulse.gd").LABELS.get(e.participants[0],"Служба")
	if e.kind=="delay" and e.has("amount"):return "%d с"%e.amount
	if e.kind=="witness" and "player" in e.get("participants",[]):return "Вы видели"
	if ref.begins_with("atlas.gate."):return "Врата №%d"%(int(ref.get_slice(".",2))+1)
	if ref.begins_with("atlas.site."):return "Площадка №%d"%(int(ref.get_slice(".",2))+1)
	if e.kind=="closure":return "Маршрут"
	if e.kind=="item" and e.has("amount"):return "Получен" if e.amount>0 else "Передан"
	return "День %d"%(1+(int(e.tick)+21600)/43200)

func details(s,e:Dictionary,r:Rect2):
	var link_count:int=links.get(e.event_id,[]).size()
	var title:String=subject(e)
	s.text(title,Rect2(r.position,Vector2(r.size.x,38)),20,T.GOLD)
	s.text(when(e)+"  ·  "+status(e)+"  ·  "+context_line(e),Rect2(r.position+Vector2(0,40),Vector2(r.size.x,36)),16,T.PAPER)
	s.text("Причины  %d     Следствия  %d"%[e.get("causes",[]).size(),link_count],Rect2(r.position+Vector2(0,79),Vector2(r.size.x,32)),16,T.MUTED)

func cause_panel(s,rect:Rect2):
	var r:=rect.grow(-14)
	var e:=selected
	if s.active=="contacts":
		e={}
		var token:=selected_contact.trim_suffix(".contact")
		for item in chronology:
			if token.begins_with("life.") and item.target_ref.begins_with(token+".") and live.has(item.event_id):
				e=item
				break
	if not e.is_empty():
		details(s,e,r)
		s.phone_button("journal/open/"+e.event_id,"Показать связи",Rect2(r.position+Vector2(0,122),Vector2(r.size.x,54)),true)
	else:
		s.text("Встречи и решения",Rect2(r.position,Vector2(r.size.x,38)),21,T.GOLD)
		s.text("Здесь появятся связи известных событий.",Rect2(r.position+Vector2(0,48),Vector2(r.size.x,65)),17,T.MUTED,true)
	if s.ports.current_scope() and r.size.y>=340.:
		photos(s,Rect2(r.position+Vector2(0,194),r.size-Vector2(0,194)),e)

static func album_frame(raw:PackedByteArray)->bool:
	# Only PhotoOS single-frame VP8, VP8L or VP8X. Bound decode dimensions
	# before passing a possibly truncated user:// file to the image loader.
	if raw.size()<30 or raw.decode_u32(4)+8!=raw.size():return false
	if raw.slice(0,4).get_string_from_ascii()!="RIFF" or raw.slice(8,12).get_string_from_ascii()!="WEBP":return false
	match raw.slice(12,16).get_string_from_ascii():
		"VP8 ":return raw.decode_u16(26)==512 and raw.decode_u16(28)==288
		"VP8L":return raw[20]==47 and (raw.decode_u32(21)&0xfffffff)==511+(287<<14)
		"VP8X":return not (raw[20]&2) and raw[26]==0 and raw[29]==0 and raw.decode_u16(24)==511 and raw.decode_u16(27)==287
	return false

func full_photo(s):
	var area:Rect2=s.area.grow(-6.)
	s.rectangle(area,Color("141e27f8"),14)
	var r:=area.grow(-16.)
	s.text("ФОТОАЛЬБОМ",Rect2(r.position,Vector2(210,54)),22,T.GOLD)
	s.phone_button("back","‹  В журнал",Rect2(r.end.x-170,r.position.y,170,54))
	if not s.ports.current_scope() or s.ports.scope.slot!=album_id:
		s.text("Альбом этого слота недоступен.",Rect2(r.position+Vector2(0,72),Vector2(r.size.x,47)),20,T.MUTED)
		return
	var hint:="Снимки из того же района и витка. Они не подтверждают событие."
	s.text(hint,Rect2(r.position+Vector2(215,0),Vector2(r.size.x-405,54)),17,T.MUTED,true)
	photos(s,Rect2(r.position+Vector2(0,65),r.size-Vector2(0,65)),photo_context,true)

func photos(s,r:Rect2,e:Dictionary,expanded:=false):
	# A photo from the region and loop is context only. It does not certify
	# the selected incident or a relationship. Never start the camera here.
	var scope:Dictionary=s.ports.scope
	var slot:String=scope.slot
	if slot!=album_id:
		album_id=slot
		photo_key=""
		photo_cache.clear()
		photo_texture=null
	if not s.album:s.album=Album.new(slot)
	if not s.album.folder.ends_with("/"+slot+"/"):return
	var region:String=e.get("region_id",scope.region_id)
	var loop:String=str(e.get("timeline_id",scope.timeline_id))
	if not e.is_empty() and not e.has("timeline_id"):
		# Harvest omits the timeline column. The contract keeps its tN.eM ID.
		var token:String=e.get("event_id","").get_slice(".",0)
		loop=token.substr(1) if token.begins_with("t") and token.substr(1).is_valid_int() else ""
	photo_names=[]
	for file in s.album.files:
		if not photo_cache.has(file):photo_cache[file]=s.album.metadata(file)
		var tags:Dictionary=photo_cache[file]
		if loop!="" and tags.get("region_id")==region and str(tags.get("timeline_id",""))==loop:photo_names.append(file)
	if not photo_names:
		photo_texture=null
		photo_key=""
		s.text("В этом витке нет снимков отсюда.",Rect2(r.position,Vector2(r.size.x,56)),16,T.MUTED,true)
		return
	photo_index=clampi(photo_index,0,photo_names.size()-1)
	var name:String=photo_names[photo_index]
	var tags:Dictionary=photo_cache[name]
	if photo_key!=name:
		photo_texture=null
		photo_key=name
		var path:String=s.album.folder+name
		if FileAccess.file_exists(path):
			var f:=FileAccess.open(path,FileAccess.READ)
			if f and f.get_length()<=1048576:
				var raw:=f.get_buffer(f.get_length())
				# The slot album writes only its bounded 512 x 288 WebP.
				var img:=Image.new()
				if album_frame(raw) and img.load_webp_from_buffer(raw)==OK and img.get_size()==Vector2i(512,288):
					photo_texture=ImageTexture.create_from_image(img)
	var caption:String=P.LABELS.get(region,"Альбом")+"  ·  "+str(tags.get("clock",""))+"  "+str(tags.get("weather",""))
	if expanded:
		caption+="   ·   Виток "+loop+"   ·   "+("Свободная камера" if tags.get("free_camera")==true else "Камера")
		if tags.get("pinned")==true:caption+="   ·   Закреплено"
	else:
		photo_context={"region_id":region,"timeline_id":loop}
		caption+="   ·   Открыть" if photo_texture else ""
	s.text(caption,Rect2(r.position,Vector2(r.size.x,30)),16,T.GOLD)
	var frame:=Rect2(r.position+Vector2(0,32),r.size-Vector2(0,88))
	if photo_texture:
		if not expanded:
			var open:Button=s.phone_button("journal/expand/photo","",frame)
			open.accessibility_name="Открыть фотографию · "+caption
			frame=frame.grow(-4)
		var pic:=TextureRect.new()
		pic.texture=photo_texture
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
		s.add_child(pic)
		pic.position=frame.position
		pic.size=frame.size
	else:s.text("Снимок недоступен",frame,17,T.MUTED)
	page_buttons(s,Rect2(r.position.x,r.end.y-48.,r.size.x,46),photo_index,photo_names.size(),"photo")

func subset()->Array:
	if filter=="all":return chronology
	return chronology.filter(func(e):
		if filter=="pinned":return anchors.has(e.event_id)
		if filter=="people":return str(e.target_ref).begins_with("life.") or e.kind=="trust"
		return e.status=="undone" or e.status=="archived")

func seams(s,list:Rect2,r:Rect2):
	displayed=subset()
	var slots:=maxi(1,floori((list.size.y-108.)/78.))
	var total:=maxi(1,ceili(displayed.size()/float(slots)))
	var i:int=displayed.find(index_by_id.get(selected_event,{}))
	if focus_on_entry and i>=0:event_page=i/slots
	focus_on_entry=false
	event_page=clampi(event_page,0,total-1)
	if i<0 or i/slots!=event_page:
		selected_event="" if not displayed else displayed[event_page*slots].event_id
		link_page=0
	selected=index_by_id.get(selected_event,{})
	s.text("ВРЕМЕННЫЕ ШВЫ  ·  "+str(displayed.size()),Rect2(list.position,Vector2(list.size.x,40)),18,T.GOLD)
	for n in slots:
		var j:=event_page*slots+n
		if j>=displayed.size():break
		var item:Dictionary=displayed[j]
		var caption:String=subject(item)+"\n"+when(item)+"  ·  "+status(item)
		event_button(s,"journal/event/"+str(j),caption,Rect2(list.position+Vector2(0,46+n*78),Vector2(list.size.x,70)),item.event_id==selected_event)
	page_buttons(s,Rect2(list.position.x,list.end.y-48,list.size.x,46),event_page,total,"events")
	var w:float=(r.size.x-4*8.)/5.
	for k in FILTERS.size():
		var key:String=FILTERS.keys()[k]
		s.phone_button("journal/filter/"+key,FILTERS[key],Rect2(r.position+Vector2(k*(w+8.),0),Vector2(w,50)),filter==key)
	s.phone_button("journal/trail/back","К предыдущему",Rect2(r.end.x-w,r.position.y,w,50)).disabled=history.is_empty()
	if not selected:
		s.text("В этой группе пока нет записей.",Rect2(r.position+Vector2(0,92),Vector2(r.size.x,74)),21,T.MUTED,true)
		return
	var left:Array=selected.get("causes",[])
	var right:Array=links.get(selected_event,[])
	var width:=r.size.x*.288
	var mid:=r.get_center()
	var detail:=Rect2(mid-Vector2(width*.5,85),Vector2(width,170))
	s.rectangle(detail,Color("453b2be8"),10)
	details(s,selected,detail.grow(-10))
	var mode:String={"all":"Все условия","any":"Любая причина","max":"Наибольший вклад","min":"Наименьший вклад","sum":"Сумма вкладов"}.get(selected.get("mode",""),"")
	var note:String="Якорь" if anchors.has(selected_event) else mode if left else "Эхо" if selected.status=="archived" else "Событие"
	s.text(note+"  ·  "+selected_event,Rect2(detail.position.x+10,detail.end.y-35,width-20,27),15,T.MUTED)
	var count:=maxi(1,floori((r.size.y-181.)/76.))
	var pages:=maxi(1,ceili(maxi(left.size(),right.size())/float(count)))
	link_page=clampi(link_page,0,pages-1)
	for side in 2:
		var edges:Array=left if side==0 else right
		var x:=r.position.x if side==0 else r.end.x-width
		s.text("ПРИЧИНЫ" if side==0 else "ПОСЛЕДСТВИЯ",Rect2(x,r.position.y+62,width,40),17,T.GOLD)
		var visible:=clampi(edges.size()-link_page*count,0,count)
		if not visible:s.text("Нет видимых связей",Rect2(x,mid.y-22,width,44),16,T.MUTED)
		for n in visible:
			var id:String=edges[link_page*count+n]
			var e:Dictionary=index_by_id[id]
			var at:=Rect2(x,mid.y+(n-(visible-1)*.5)*76-33,width,66)
			var a:=Vector2(at.end.x,at.get_center().y) if side==0 else Vector2(detail.end.x,mid.y)
			var b:=Vector2(detail.position.x,mid.y) if side==0 else Vector2(at.position.x,at.get_center().y)
			var effective:bool=live.has(id) and live.has(selected_event)
			edge(s,a,b,effective)
			var label:=subject(e)+"\n"+when(e)+" · "+status(e)
			event_button(s,"journal/link/"+id,label,at,effective)
	if pages>1:page_buttons(s,Rect2(detail.position.x,r.end.y-50,width,46),link_page,pages,"links")
	else:s.text("Сплошная линия — действует   ·   Пунктир — вне текущей ветви",Rect2(r.position.x,r.end.y-44,r.size.x,38),16,T.MUTED)

class Connector extends Control:
	var start:Vector2
	var end:Vector2
	var live:bool
	func _draw():
		var color:=T.GOLD if live else T.MUTED
		var a:=Vector2((start.x+end.x)*.5,start.y)
		var b:=Vector2(a.x,end.y)
		if live:draw_polyline(PackedVector2Array([start,a,b,end]),color,2.,true)
		else:
			for pair in [[start,a],[a,b],[b,end]]:
				if pair[0]!=pair[1]:draw_dashed_line(pair[0],pair[1],color,2.,6.)
		draw_polyline(PackedVector2Array([end+Vector2(-7,-5),end,end+Vector2(-7,5)]),color,2.,true)

func edge(s,a:Vector2,b:Vector2,effective:bool):
	var line:=Connector.new()
	line.start=a
	line.end=b
	line.live=effective
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.size=s.size
	s.add_child(line)

func choose(s,id:String):
	var part:=id.get_slice("/",1)
	var arg:=id.get_slice("/",2)
	match part:
		"contact":
			if arg.is_valid_int() and int(arg)>=0 and int(arg)<contacts.size():
				selected_contact=contacts[int(arg)].id
				s.active="contacts"
				reset_tab()
		"event":
			if arg.is_valid_int() and int(arg)>=0 and int(arg)<displayed.size():
				selected_event=str(displayed[int(arg)].get("event_id",""))
				link_page=0
				photo_index=0
		"open","link","trail":
			if part=="trail":
				if not history:return
				arg=history.pop_back()
			elif part=="link":
				if arg not in links.get(selected_event,[]) and arg not in selected.get("causes",[]):return
				history.append(selected_event)
				if history.size()>32:history.pop_front()
			if not index_by_id.has(arg):return
			s.active="seams"
			selected_event=arg
			filter="all"
			link_page=0
			focus_on_entry=true
		"filter":
			if not FILTERS.has(arg):return
			filter=arg
			event_page=0
			link_page=0
		"expand":
			if s.active!="journal_photo" and photo_texture and s.ports.current_scope():
				s.push("journal_photo")
			return
		"photo":photo_index+=1 if arg=="next" else -1
		"links":link_page+=1 if arg=="next" else -1
		"contacts":contact_page+=1 if arg=="next" else -1
		"jump":
			event_page=0 if arg=="first" else 99999 # clamped against this filter on rebuild
			selected_event=""
			photo_index=0
		"events":
			event_page+=1 if arg=="next" else -1
			selected_event=""
			photo_index=0
	s.rebuild()
