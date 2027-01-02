extends "../theme/sheet.gd"
const P=preload("ports.gd")
const Album=preload("album.gd")
const S=preload("../session.gd")
const APPS:={"messages":"Сообщения","spark":"Искра","gallery":"Камера","nav":"Навигатор","radio":"Радио","notes":"Заметки","echo":"Эхо"}
const BAG:={"pocket":"При себе","clues":"Улики и письма","clothing":"Одежда","trunk":"Багажник"}
const LOG:={"contacts":"Люди","events":"Хронология","notes":"Записи"}
const LABEL:={"answer":"Позвонить","end_call":"Закончить","read":"Прочитать","reply":"Ответить","invite":"Предложить встречу","decline":"Отказаться","stop_contact":"Прервать контакт","use":"Использовать","equip":"Надеть","play":"Слушать","stop":"Стоп","favourite":"В избранное","restore":"Восстановить","replay":"Повторить голос","talk":"Поговорить","help":"Помочь","ride":"Подвезти","share":"Поделиться"}
const EMPTY:={"messages":"Здесь появятся полученные сообщения и записи разговоров.","echo":"Пока слышен только собственный голос.","spark":"Сейчас нет доступных знакомств.","radio":"Аудиокаталог недоступен. Звук игры не меняется.","trunk":"Подойдите к доступному багажнику.","notes":"Здесь останутся найденные записи.","contacts":"Пока нет записанных встреч.","clues":"Нет собранных улик и писем.","events":"Хронология пуста.","clothing":"Гардероб недоступен.","pocket":"Нет предметов для быстрого выбора."}
var ports:=P.new()
var album
var lens:=preload("lens.gd").new()
const PhotoPanel=preload("photo_panel.gd")
var journal:=preload("journal_panel.gd").new()
var photo_clock:Label
var photo_horizon:Label
var journal_hidden:Node
var page_index:=0
var pending:=""
var pending_action:=""
var note:=""
var box:=Rect2()
var entry:={}
var busy:=false
var epoch:=0
var series:={}
var stream:=[]
var group:=""
var scroll_body:RichTextLabel
var scroll_pointer:=-1
var physical:=false
const PHONE_APPS:=["messages","spark","gallery","nav","radio","notes"]
const PHONE_LABELS:=["Сообщения","Искра","Камера","Навигатор","Радио","Заметки"]
const BADGE:={"pocket":"pocket","clues":"notes","trunk":"trunk","clothing":"clothing","events":"time","contacts":"people"}

func mount(hub,initial:String):
	group=initial
	series=BAG if initial=="items" else LOG if initial=="people" else APPS
	if initial=="items": initial="pocket"
	if initial=="people": initial="contacts"
	ports.refresh(hub)
	if group=="people" and hub.field:
		var mission=hub.game.get_node_or_null("MissionHUD")
		if is_instance_valid(mission) and mission.visible:
			journal_hidden=mission
			mission.hide()
	if ports.ledger and ports.ledger.has_signal("rewind_started"): ports.ledger.connect("rewind_started",on_rewind)
	super(hub,initial)

func on_rewind(_transaction):
	suspend()
	if is_inside_tree(): h.close()

# The content's typography is measured in canvas coordinates (not string
# length): Cyrillic, wider glyphs and icons cannot consume each other's space.
func phone_button(id:String,title:String,r:Rect2,chosen:=false,icon_id:="",icon_width:=24)->Button:
	var b:=btn(id,title,r,chosen)
	b.custom_minimum_size.y=minf(54.,r.size.y)
	b.size=r.size
	if icon_id!="": mark(b,icon_id,icon_width)
	var font:=b.get_theme_font("font")
	var px:int=21+2*O.values.text_scale
	var available:=maxf(16.,r.size.x-32.-(icon_width+12 if icon_id!="" else 0))
	while px>12 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>available: px-=1
	b.add_theme_font_size_override("font_size",px)
	var base:=Color("d8b46c22") if chosen else Color("222d36ef")
	for state in ["normal","hover","pressed","hover_pressed"]:
		var shade:=base.lightened(.10) if state=="hover" else base.darkened(.12) if state=="pressed" else base
		b.add_theme_stylebox_override(state,T.box(shade,Color("d8b46cba") if chosen else Color("9bb1be43"),12,2 if chosen else 1))
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",T.GOLD if chosen else T.PAPER)
	return b

func build():
	scroll_body=null
	scroll_pointer=-1
	photo_clock=null
	photo_horizon=null
	h.background.color=Color.TRANSPARENT if active=="lens" or physical else Color("0c141c94")
	if physical:
		portrait()
		return
	if active=="lens":
		PhotoPanel.build(self)
		return
	if group=="people":
		journal.build(self)
		return
	var w:=minf(1180.,area.size.x*.94)
	var ht:=minf(685.,area.size.y)
	var body:=Rect2(area.get_center()-Vector2(w,ht)*.5,Vector2(w,ht))
	rectangle(body,Color("182129ef"),22)
	var x:=body.position.x+24.
	var y:=body.position.y+12.
	var width:=w-48.
	var nameplate:String={"items":"Вещи и улики","people":"Люди и хронология"}.get(group,"Телефон")
	var region:String=P.LABELS[ports.scope.region_id]
	text(nameplate,Rect2(x,y,width*.39,54),27+O.values.text_scale,T.PAPER)
	var place:=text(region+"   "+str(ports.model.get("clock","")),Rect2(x+width*.40,y,width*.38,54),19,T.GOLD)
	place.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	phone_button("back","Назад" if stack or group=="echo" else "Закрыть",Rect2(x+width-148,y,148,54),false,"back",21)
	rectangle(Rect2(x,y+58,width,2),Color("9bb1be43"),0)
	if active=="phone":
		launcher(x,y+70.,width,ht-103.)
		return
	var rail:=clampf(width*.26,205.,280.)
	var row:=minf(73.,(ht-94.)/series.size())
	for i in series.size():
		var key:String=series.keys()[i]
		var suffix:="  ·  %d"%int(ports.model.unread) if key=="messages" and ports.model.get("unread",0)>0 else ""
		var app:=phone_button("app/"+key,series[key]+suffix,Rect2(x,y+70+i*row,rail,row-6.),key==active,BADGE.get(key,key),24)
		app.alignment=HORIZONTAL_ALIGNMENT_LEFT
	box=Rect2(x+rail+24,y+70,width-rail-24,ht-104)
	if active=="nav": navigation()
	elif active=="gallery": gallery()
	else: reader()
	if note!="":
		var notice:=text(note,Rect2(box.position.x,box.end.y-111,box.size.x,48),17,T.GOLD,true)
		notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

# Portrait artwork is the real PhoneOS view, not a second data source.
# Its dimensions are fixed by the emissive screen quad, not device pixels.
func portrait_label(copy:String,r:Rect2,px:int,tint:=T.PAPER,center:=false)->Label:
	var line:=text(copy,r,px,tint)
	if center: line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return line

# Original handset-specific solid pictograms. Cache the seven small textures
# once, without adding an asset import or a second viewport.
const APP_GLYPHS:={
	"messages":'<path d="M12 3C6.5 3 2 6.5 2 11s4.5 8 10 8c1.2 0 2.3-.2 3.3-.5L20 21l-1-4.2c1.9-1.5 3-3.5 3-5.8C22 6.5 17.5 3 12 3Z"/>',
	"spark":'<path d="M13.8 1.5 3 14h8l-1 8.5L21 10h-8l.8-8.5Z"/><path d="M20 1v5m-2.5-2.5h5" stroke="white" stroke-width="1.6" stroke-linecap="round"/>',
	"gallery":'<path fill-rule="evenodd" d="M3 6h4l2-3h6l2 3h4a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2Zm9 2.5a5.5 5.5 0 1 0 0 11 5.5 5.5 0 0 0 0-11Z"/><circle cx="12" cy="14" r="3.5"/>',
	"nav":'<path d="M2 10 22 2 15 22l-4.4-8L2 10Z"/>',
	"radio":'<path d="m5 6 13-4" stroke="white" stroke-width="1.6" stroke-linecap="round"/><path fill-rule="evenodd" d="M3 7h18a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2Zm5.5 3a4 4 0 1 0 0 8 4 4 0 0 0 0-8Zm6 1v2h6v-2h-6Zm0 5v2h2v-2h-2Zm4 0v2h2v-2h-2Z"/><path d="M6 13h5m-5 2h5" stroke="white" stroke-width=".9"/>',
	"notes":'<path fill-rule="evenodd" d="M5 3h14a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Zm1 6v1.5h12V9H6Zm0 4v1.5h12V13H6Zm0 4v1.5h9V17H6Z"/><path d="M7 1v4m5-4v4m5-4v4" stroke="white" stroke-width="1.6" stroke-linecap="round"/>',
	"echo":'<circle cx="12" cy="12" r="3.2"/><path fill="none" stroke="white" stroke-width="1.7" stroke-linecap="round" d="M7.5 6.6a8.5 8.5 0 0 0 0 10.8m9-10.8a8.5 8.5 0 0 1 0 10.8M4.4 3.6a12 12 0 0 0 0 16.8m15.2-16.8a12 12 0 0 1 0 16.8"/>'
}
static var app_glyph_cache:={}

static func handset_icon(key:String)->Texture2D:
	if not APP_GLYPHS.has(key): return preload("../symbols.gd").get_icon(key)
	if not app_glyph_cache.has(key):
		var img:=Image.new()
		var svg:String='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="64" height="64"><g fill="white">'+APP_GLYPHS[key]+'</g></svg>'
		if img.load_svg_from_string(svg)!=OK: return preload("../symbols.gd").get_icon(key)
		app_glyph_cache[key]=ImageTexture.create_from_image(img)
	return app_glyph_cache[key]

func portrait_icon(parent:Control,key:String,r:Rect2,colour:=T.GOLD):
	var glyph:=handset_icon(key)
	if not glyph: return
	var icon:=TextureRect.new()
	icon.texture=glyph
	icon.modulate=colour
	icon.mouse_filter=MOUSE_FILTER_IGNORE
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(icon)
	icon.position=r.position
	icon.size=r.size

# A generous hit region surrounds each compact app icon. The rounded tile is
# a child decoration, not a separate input target, so the real phone touch
# projection and the existing app IDs stay intact.
func phone_tile(id:String,caption:String,r:Rect2,key:String,golden:=false)->Button:
	var tile:=phone_button(id,"",r,false)
	tile.accessibility_name=caption
	tile.tooltip_text=caption
	for state in ["normal","hover","pressed","hover_pressed"]:
		var fill:=Color.TRANSPARENT if state=="normal" else Color("ffffff0e") if state=="hover" else Color("d8b46c17")
		tile.add_theme_stylebox_override(state,T.box(fill,Color.TRANSPARENT,16,0))
	var side:=78. if golden else 72.
	var pane:=Panel.new()
	pane.mouse_filter=MOUSE_FILTER_IGNORE
	var style:=T.box(Color("ad8746") if golden else Color("34414c"),Color("f5d996") if golden else Color("84919b66"),19,2 if golden else 1)
	style.shadow_color=Color("d8b46c55") if golden else Color("00000055")
	style.shadow_size=11 if golden else 3
	style.shadow_offset=Vector2(0,1 if golden else 2)
	pane.add_theme_stylebox_override("panel",style)
	tile.add_child(pane)
	pane.position=Vector2((r.size.x-side)*.5,7)
	pane.size=Vector2.ONE*side
	portrait_icon(pane,key,Rect2(Vector2(15,15),Vector2.ONE*(side-30.)),Color("fff2d6") if golden else Color("e9e2d4"))
	var title:=T.label(tile,caption,19+O.values.text_scale,T.GOLD if golden else T.PAPER)
	title.position=Vector2(1,side+11.)
	title.size=Vector2(r.size.x-2.,r.size.y-side-12.)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var px:int=19+O.values.text_scale
	var font:=title.get_theme_font("font")
	while px>13 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>title.size.x: px-=1
	title.add_theme_font_size_override("font_size",px)
	return tile

func online_label()->String:
	if not ports.model.has("online"): return "Связь —"
	return "В сети" if ports.model.online else "Нет сети"

func portrait_footer(x:float,bottom:float,inner:float):
	# Retain the same broad touch targets, while making the navigation read
	# like the handset's system bar rather than two giant app cards.
	rectangle(Rect2(x,bottom+1,inner,1),Color("7787944b"),0)
	var back_button:=phone_button("back","Убрать" if active=="phone" else "Назад",Rect2(x,bottom+6,inner*.48,93),false,"back",19)
	var full_button:=phone_button("full","Развернуть",Rect2(x+inner*.52,bottom+6,inner*.48,93),false,"res",19)
	for bar in [back_button,full_button]:
		for state in ["normal","hover","pressed","hover_pressed"]:
			var fill:=Color.TRANSPARENT if state=="normal" else Color("ffffff0c") if state=="hover" else Color("d8b46c16")
			bar.add_theme_stylebox_override(state,T.box(fill,Color.TRANSPARENT,13,0))
		bar.add_theme_font_size_override("font_size",17+O.values.text_scale)

func portrait():
	area=Rect2(Vector2.ZERO,size)
	var w:=area.size.x
	var ht:=area.size.y
	var x:=18.
	var inner:=w-2.*x
	rectangle(area,Color("202a33"),0)
	# Time and network are actual game data. Never fabricate a battery level.
	portrait_label(str(ports.model.get("clock","—:—")),Rect2(x+4,7,inner*.46,41),30,T.PAPER)
	var connected:bool=ports.model.get("online",false)
	var status:=portrait_label(online_label(),Rect2(w-154,10,inner*.31,35),18,T.MUTED)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if ports.model.has("online"):
		rectangle(Rect2(w-27,22,8,8),Color("93b49a") if connected else Color("b39277"),4)
	portrait_label(P.LABELS.get(ports.scope.region_id,""),Rect2(x+4,46,inner-8.,25),17,T.MUTED)
	var bottom:=ht-111.
	if active=="phone":
		portrait_launcher(x,84.,inner,bottom-84.)
	else:
		var label:String=PHONE_LABELS[PHONE_APPS.find(active)] if active in PHONE_APPS else series.get(active,"Камера")
		if active=="echo": label="ЭХО · ОТМЕНЁННЫЕ ВИТКИ"
		portrait_label(label,Rect2(x,80,inner,45),27 if active!="echo" else 23,T.GOLD)
		rectangle(Rect2(x,127,inner,1),Color("d8b46c66"),0)
		box=Rect2(x,140,inner,bottom-147.)
		if active=="nav": navigation()
		elif active=="gallery": gallery()
		else: reader()
		if note!="":
			var note_y:=box.end.y-62.
			if is_instance_valid(scroll_body): note_y=scroll_body.position.y+scroll_body.size.y+2.
			text(note,Rect2(box.position.x,note_y,box.size.x,54),17,T.GOLD,true)
	portrait_footer(x,bottom,inner)

func portrait_launcher(x:float,y:float,w:float,available:float):
	var contact:Array=ports.records("messages")
	var unread:int=ports.model.get("unread",0)
	var notice:=phone_button("notice/messages","",Rect2(x,y,w,107))
	notice.accessibility_name="Открыть сообщения"
	for state in ["normal","hover","pressed","hover_pressed"]:
		var shade:=Color("53606b") if state=="normal" else Color("606c76") if state=="hover" else Color("404c57")
		notice.add_theme_stylebox_override(state,T.box(shade,Color("bac5ce55"),17,1))
	portrait_icon(notice,"messages",Rect2(14,16,32,32),Color("e6decd"))
	var caption:String="Сообщения" if contact.is_empty() else str(contact[0].get("title","Сообщения"))
	if unread>0: caption+=" · "+str(unread)
	var title:=T.label(notice,caption,22,T.PAPER); title.position=Vector2(55,7); title.size=Vector2(w-68,35)
	var body:=T.label(notice,"Новых записей нет" if contact.is_empty() else str(contact[0].get("body","")),19,Color("f2f2ef"))
	body.position=Vector2(55,44)
	body.size=Vector2(w-68,54)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.clip_text=true
	body.max_lines_visible=2
	# Three columns by two rows like the physical handset reference; no
	# full-card framing or arbitrary application count. Echo remains distinct.
	var gap:=8.
	var width:=(w-gap*2.)/3.
	var row:=120.
	var top:=y+maxf(132.,available*.285)
	for i in PHONE_APPS.size():
		var key:String=PHONE_APPS[i]
		var caption_app:String=PHONE_LABELS[i]
		var tile:=Rect2(x+(i%3)*(width+gap),top+floori(i/3.)*(row+8.),width,row)
		var icon_button:=phone_tile("app/"+key,caption_app,tile,key)
		if key=="messages" and unread>0:
			var badge:=Label.new()
			badge.text=str(mini(unread,99))+("+" if unread>99 else "")
			badge.add_theme_font_size_override("font_size",15)
			badge.add_theme_color_override("font_color",Color("fff5da"))
			badge.add_theme_stylebox_override("normal",T.box(Color("8a5739"),Color("f0cc8eaa"),10,1))
			badge.mouse_filter=MOUSE_FILTER_IGNORE
			badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			icon_button.add_child(badge)
			badge.position=Vector2(width*.5+18.,0)
			badge.size=Vector2(30,24)
	phone_tile("app/echo","Эхо",Rect2(x+(w-122.)*.5,y+available-125.,122,120),"echo",true)

func _notice_state() -> Array:
	# Compare only what the launcher draws. Never stringify private conversations.
	var rows:Array=ports.records("messages")
	var first:Dictionary={} if rows.is_empty() else rows[0]
	return [ports.scope.duplicate(),ports.model.get("clock"),ports.model.get("online"),
		ports.model.get("unread"),first.get("title"),first.get("body")]

func refresh_physical()->bool:
	if not physical or busy: return false
	var was:=_notice_state()
	var old_scope:Dictionary=ports.scope.duplicate()
	if active=="phone" or not ports.current_scope():
		ports.refresh(h)
		var now:=_notice_state()
		if was!=now:
			if old_scope!=ports.scope:
				pending=""
				pending_action=""
				page_index=0
			rebuild()
			return true
	return false

func launcher(x:float,y:float,w:float,available:float):
	var sidebar:=floorf(w*.36)
	var left_box:=Rect2(x,y,sidebar,available)
	rectangle(left_box,Color("202d37f5"),15)
	var padding:=19.
	text("В ПУТИ",Rect2(x+padding,y+10,sidebar-2*padding,40),16,T.GOLD)
	var chapter:String=h.host.chart.chapter if h.field else P.sentence(h.game.chapters[h.game.stage])
	text(chapter,Rect2(x+padding,y+59,sidebar-2*padding,90),27,T.PAPER,true)
	var goal:String=h.host.chart.goal_name if h.field else preload("../hud/readout.gd").objective(h.game)
	text(goal,Rect2(x+padding,y+158,sidebar-2*padding,maxf(60.,available-322.)),19,T.MUTED,true)
	for i in 2:
		var id:String=["local","items"][i]
		var quick:=phone_button(id,["Карта","Вещи и улики"][i],Rect2(x+12,left_box.end.y-131+60*i,sidebar-24,54),false,["map","pocket"][i],23)
		quick.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var deck_x:=left_box.end.x+17
	var width:=(w-sidebar-29.)*.5
	var row:=minf(115.,available*.25)
	for i in APPS.size():
		var key:String=APPS.keys()[i]
		var label:String=APPS[key]
		if key=="messages" and ports.model.get("unread",0)>0: label+="  ·  %d"%int(ports.model.unread)
		var card:=phone_button("app/"+key,label,Rect2(deck_x+i%2*(width+12.),y+floori(i/2.)*row,width,row-10.),false,key,30)
		card.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var prefs:=phone_button("settings","Настройки",Rect2(deck_x+width+12.,y+3.*row,width,row-10.),false,"settings",30)
	prefs.alignment=HORIZONTAL_ALIGNMENT_LEFT

func headline(meta:String,title:String):
	if physical:
		if active=="spark":
			# Existing entries are offers, not fake dating profiles. A
			# symbolic portrait is used only when no actual portrait is supplied.
			rectangle(Rect2(box.position,Vector2(box.size.x,132)),Color("202d37f6"),14)
			var portrait_r:=Rect2(box.position+Vector2(10,11),Vector2(108,108))
			var portrait_path:String=str(entry.get("portrait_path",""))
			# Use a real existing character portrait only for a known actor in
			# an already-authorized record. Do not invent a dating profile.
			var parts:=str(entry.get("id","")).split(".")
			if portrait_path.is_empty() and entry.get("known",false) and parts.size()>2 and parts[0]=="life" and parts[1] in ["alina","vera","kira","mei"]:
				portrait_path="res://assets/characters/hero_v4/portraits/"+parts[1]+".svg"
			if portrait_path.begins_with("res://") and ResourceLoader.exists(portrait_path):
				var image:=TextureRect.new()
				image.texture=load(portrait_path) as Texture2D
				image.mouse_filter=MOUSE_FILTER_IGNORE
				image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				add_child(image)
				image.position=portrait_r.position
				image.size=portrait_r.size
			else: portrait_icon(self,"people",portrait_r,T.GOLD)
			var segments:=title.split(" · ",false,1)
			if segments.size()==2 and entry.get("known",false):
				text(segments[1],Rect2(box.position+Vector2(128,10),Vector2(box.size.x-141,45)),27+O.values.text_scale,T.PAPER,true)
				text(segments[0],Rect2(box.position+Vector2(128,53),Vector2(box.size.x-141,68)),20+O.values.text_scale,T.GOLD,true)
			else: text(title,Rect2(box.position+Vector2(127,12),Vector2(box.size.x-141,108)),25+O.values.text_scale,T.PAPER,true)
			return
		if active=="echo":
			var generation:String=str(ports.scope.get("timeline_id",""))
			portrait_icon(self,"echo",Rect2(box.position+Vector2(0,2),Vector2(52,36)),T.GOLD)
			var stamp:String="Виток "+generation if generation.is_valid_int() else "Архив памяти"
			text(stamp+"   ·   "+str(stream.size())+" записей",Rect2(box.position+Vector2(60,0),Vector2(box.size.x-60,37)),18,T.GOLD)
		else: text(meta,Rect2(box.position,Vector2(box.size.x,32)),18,T.GOLD)
		text(title,Rect2(box.position+Vector2(0,40),Vector2(box.size.x,94)),25+O.values.text_scale,T.PAPER,true)
		return
	text(meta,Rect2(box.position,Vector2(box.size.x,32)),17,T.GOLD)
	text(title,Rect2(box.position+Vector2(0,38),Vector2(box.size.x,78)),25+O.values.text_scale,T.PAPER,true)

func paragraph(copy:String):
	# Letter histories are unbounded; never silently ellipsize the body.
	scroll_body=RichTextLabel.new()
	scroll_body.bbcode_enabled=false
	scroll_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	scroll_body.add_theme_font_size_override("normal_font_size",21+2*O.values.text_scale)
	scroll_body.add_theme_color_override("default_color",T.MUTED)
	scroll_body.mouse_filter=MOUSE_FILTER_STOP
	scroll_body.selection_enabled=false
	scroll_body.scroll_active=true
	scroll_body.text=copy
	scroll_body.accessibility_name="Полный текст записи"
	add_child(scroll_body)
	scroll_body.position=box.position+Vector2(0,145 if physical else 117)
	scroll_body.size=Vector2(box.size.x,maxf(50.,box.size.y-(160. if physical else 238.)-(56. if physical and note!="" else 0.)))

func action_strip(actions:Dictionary):
	if physical:
		var count:=actions.size()
		if count==0: return
		var rows_n:=ceili(count/2.)
		var cell:=box.size.x if count==1 else (box.size.x-8.)*.5
		var pad:=100.
		if is_instance_valid(scroll_body):
			var body_end:=box.end.y-rows_n*pad-12.-(56. if note!="" else 0.)
			scroll_body.size.y=maxf(50.,body_end-scroll_body.position.y)
		# Page navigation is secondary; an actual action or confirmation is
		# the gold choice. Use the whole last row for an odd action count.
		var primary:=""
		for key in actions:
			if key=="confirm" or key=="chrono" or str(key).begins_with("do/"):
				primary=key
				break
		if primary.is_empty():
			for key in actions:
				if key not in ["prev","next","cancel","back"]:
					primary=key
					break
		for i in count:
			var id:String=actions.keys()[i]
			var full_last:bool=count%2==1 and i==count-1
			var r:=Rect2(box.position.x+(i%2)*(cell+8.),box.end.y-rows_n*pad+floori(i/2.)*pad,box.size.x if full_last else cell,pad-7.)
			phone_button(id,actions[id],r,id==primary)
		return
	var span:=box.size.x/maxi(1,actions.size())
	for i in actions.size():
		var id:String=actions.keys()[i]
		phone_button(id,actions[id],Rect2(box.position.x+i*span,box.end.y-60,span-6,60),i==0)

func reader():
	stream=ports.library(h,active)
	if stream.is_empty():
		entry={}
		headline(series[active],"Пока нет записей")
		paragraph("В багажнике нет вещей." if active=="trunk" and ports.model.get("near_trunk",false) else EMPTY.get(active,"Записей пока нет."))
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
			var caption:String=entry.get("button",LABEL[key])
			# A real courtship offer and an offer to remain friends share
			# offer verbs with other parts of the world. Reflect the actual
			# record in the UI while retaining the original action ID.
			if active=="spark" and entry.get("known",false):
				var actor_parts:=str(entry.id).split(".")
				if actor_parts.size()>3 and actor_parts[0]=="life":
					if actor_parts[2]=="pair" and key=="invite": caption="Согласиться на свидание"
					elif actor_parts[2]=="friends" and key=="decline": caption="Остаться друзьями"
			ops["do/"+key]=caption
	if ops.size()<3:
		if physical and active=="spark": ops["app/messages"]="Переписка"
		elif active in ["notes","messages"]: ops.items="К уликам"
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
	frame.size=box.size-Vector2(0,254 if physical else 140)
	add_child(frame)
	var img:=Image.load_from_file(album.folder+file)
	if img: frame.texture=ImageTexture.create_from_image(img)
	var actions:={"lens":"Камера"}
	if n>1: actions.merge({"prev":"Раньше","next":"Дальше"})
	if not tags.get("pinned",false): actions.delete="Удалить"
	action_strip(actions if pending=="" else {"cancel":"Отмена","confirm":"Удалить кадр"})

func _draw():
	if active!="lens" or lens.controls_hidden or not is_instance_valid(lens.view): return
	var dims:=size
	var width:=minf(dims.x,dims.y*16./9.)
	var frame:=Rect2((dims-Vector2(width,width*9./16.))*.5,Vector2(width,width*9./16.))
	if lens.guides:
		draw_rect(frame,Color("d8b46c92"),false,1.)
		for i in [1,2]:
			var t:=float(i)/3.
			var at:=frame.position+frame.size*t
			draw_line(Vector2(at.x,frame.position.y),Vector2(at.x,frame.end.y),Color("ffffff42"),1.)
			draw_line(Vector2(frame.position.x,at.y),Vector2(frame.end.x,at.y),Color("ffffff42"),1.)
	# Real borrowed-camera pitch and roll, not a permanent combat crosshair.
	var p:=lens.view.rotation.x
	var fy:=deg_to_rad(lens.view.fov)*.5
	if lens.view.keep_aspect==Camera3D.KEEP_WIDTH:fy=atan(tan(fy)*dims.y/maxf(1.,dims.x))
	var at_y:=dims.y*.5+tan(p)/maxf(.01,tan(fy))*dims.y*.5
	if at_y>area.position.y+80. and at_y<area.end.y-90.:
		var c:=Vector2(dims.x*.5,at_y)
		var axis:=Vector2.from_angle(-lens.view.rotation.z)*47.
		draw_line(c-axis,c+axis,Color("d8b46caa"),1.4,true)
		draw_line(c-Vector2.UP*5,c+Vector2.UP*5,Color("d8b46caa"),1.4,true)

func slide(id:String,value:float):
	if active!="lens": return
	var ok:=false
	match id:
		"photo/hour":ok=lens.set_hour(value)
		"photo/ev":ok=lens.set_exposure(value)
		"photo/dof":ok=lens.set_dof(value)
	if ok:
		PhotoPanel.update(self)
		queue_redraw()
	else:
		rebuild.call_deferred()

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
	if not h.field: data.weather=["Дождь","Ясно","Гроза"][h.game.weather]
	lens.capture_tags(data)
	var ok:bool=album.add(get_viewport().get_texture().get_image(),ports.scope,data,true)
	back()
	note="Снимок в галерее" if ok else "Не удалось записать снимок"
	rebuild()

func handle(e:InputEvent)->bool:
	if busy: return true
	if is_instance_valid(scroll_body):
		if e is InputEventScreenTouch:
			if e.pressed and not e.canceled and scroll_body.get_global_rect().has_point(e.position):
				if scroll_pointer<0: scroll_pointer=e.index
				return true
			if e.index==scroll_pointer:
				scroll_pointer=-1
				return true
		elif e is InputEventScreenDrag and e.index==scroll_pointer:
			var bar:=scroll_body.get_v_scroll_bar()
			bar.value-=e.relative.y
			return true
	if active=="lens":
		if e is InputEventScreenTouch and e.pressed:
			for bar in rails.values():
				if bar.get_global_rect().has_point(e.position): return super(e)
			for b in items.values():
				if b.get_global_rect().has_point(e.position): return super(e)
		if (not (e is InputEventScreenTouch or e is InputEventScreenDrag) or not fingers.has(e.index)) and lens.input(e):
			PhotoPanel.update(self)
			queue_redraw()
			return true
	return super(e)

func choose(id:String):
	if busy: return
	note=""
	if id=="notice/messages": id="app/messages"
	if id=="full":
		h.phone_fallback(false)
		return
	if id=="back": back(); return
	if group=="people" and id.begins_with("journal/"):
		journal.choose(self,id)
		return
	if active=="lens" and id.begins_with("photo/"):
		if id=="photo/hide": lens.controls_hidden=not lens.controls_hidden
		elif id.begins_with("photo/weather/"): lens.set_weather(id.get_slice("/",2))
		elif id.begins_with("photo/focal/") and id.get_slice("/",2).is_valid_int(): lens.select_focal(int(id.get_slice("/",2)))
		rebuild()
		return
	if id.begins_with("app/"):
		if active=="phone": stack.append("phone")
		page_index=0
		pending=""
		pending_action=""
		active=id.substr(4)
		if group=="people": journal.reset_tab()
		ports.refresh(h)
	elif id.begins_with("step"):
		lens.shift([Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.UP,Vector3.DOWN][int(id.substr(4))])
		PhotoPanel.update(self)
		queue_redraw()
		return
	elif id.begins_with("do/"):
		var op:=id.substr(3)
		if entry.get("confirm","")!="":
			pending=entry.id
			pending_action=op
			note=entry.confirm
		elif active=="radio" and op in ["play","stop"]:
			ports.tune(entry.id)
			ports.refresh(h)
		elif op=="restore":
			pending=entry.id
			pending_action=op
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
				# The existing free camera needs the real gameplay viewport
				# and explicit time pause, never the portrait texture.
				if h.phone_live: h.phone_fallback(true)
				if lens.start(h): push("lens"); return
				if h.phone_live: h.phone_return_from_lens()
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
				elif pending==entry.id and not pending_action.is_empty():
					var confirmed_action:=pending_action
					var sent:=send(confirmed_action,pending,true)
					if sent and confirmed_action=="answer":
						h.close()
						return
				pending=""
				pending_action=""
			"cancel":
				pending=""
				pending_action=""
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
		pending_action=""
		rebuild()
		return
	var was_lens:=active=="lens"
	if was_lens: lens.stop()
	page_index=0
	super()
	if was_lens and h.phone_live and is_inside_tree(): h.phone_return_from_lens()

func suspend():
	super()
	scroll_pointer=-1
	epoch+=1
	busy=false
	show()
	if active=="lens": back()

func _restore_journal_hud():
	if is_instance_valid(journal_hidden): journal_hidden.show()
	journal_hidden=null

func dispose():
	_restore_journal_hud()
	epoch+=1
	lens.stop()
	super()

func _exit_tree():
	_restore_journal_hud()
	epoch+=1
	lens.stop()
