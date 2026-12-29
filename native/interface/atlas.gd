extends RefCounted
const G = preload("geography.gd")
const Glass = preload("../mobile/skin.gd")
const Board = preload("relief.gd")
const MINT = Color("67ffda")
var board: Board
var city := 0
var deck := -1
var fingers := {}
var origin := Vector2.ZERO
var moved := false
var used := []
var selected := []
var page := 0
var method:=0
var tab := 0
var search: LineEdit
var visible_rows := []
var history := ConfigFile.new()
var path := ""
var feed
var query := false
var current := 0
var locks := []
var notice := ""

func start(h,preview:=false):
	feed=h.feed if preview else h.hub.feed
	current=-1 if preview else G.family(h.chart.region)
	city=maxi(0,current)
	if not preview: method=h.chart.gps.method
	board=Board.new()
	h.add_child(board)
	board.name="AtlasRelief"
	board.flat=bool(preload("options.gd").values.calm)
	var S=preload("session.gd")
	path="user://atlas_"+(S.slot(S.active) if preview else h.scene.save_slot.validate_filename())+".cfg"
	history.load(path)
	search=LineEdit.new()
	search.placeholder_text=Glass.Words.ui("Места и районы")
	search.visible=false
	search.add_theme_font_size_override("font_size",21)
	h.add_child(search)
	search.text_changed.connect(func(_s): page=0; h.queue_redraw())
	if preview:
		h.map_center=G.LIMIT[0].get_center()
		h.map_range=5100.
		return
	if city==3: deck = 64 if h.chart.altitude>50 else (32 if h.chart.altitude>25 else 0)
	collect_locks(h)
	for i in h.scene.structure.sections.size():
		if not h.scene.structure.nodes[h.scene.structure.sections[i]].visible: board.section_mask|=1<<i

func places() -> Array:
	if feed.places.is_empty(): return G.poi(city)
	var result:=G.poi(city).duplicate()
	for row in feed.places:
		if row[4]==city: result.push_front(row.slice(0,4))
	return result

func collect_locks(h):
	var night=h.scene.districts.night_city
	if not night: return
	board.roof_open=night!=null and night.tower!=null and night.tower.roof_open()
	for i in 3:
		if not night or not night.bridges[i].collision_layer: locks.append(Vector2(16000+100*i,-8))
		if i<2 and (not night or not night.streets.bridges[i].collision_layer): locks.append(Vector2(16050+100*i,70))

func dispose():
	board.queue_free()
	search.queue_free()

func overview(h):
	var box: Rect2=G.LIMIT[city]
	h.map_center=box.get_center()
	h.map_range=maxf(box.size.y,box.size.x*h.map_rect.size.y/maxf(1.,h.map_rect.size.x))*.59
	board.yaw=0.
	board.pitch=77.

func limit(h):
	var b: Rect2=G.LIMIT[city]
	h.map_center=h.map_center.clamp(b.position,b.end)
	h.map_range=clampf(h.map_range,14.,[6600.,1700.,600.,340.][city])

func draw(h):
	var rect: Rect2=h.safe
	var q:=rect.position
	var x:=rect.end.x
	var side:=clampf(rect.size.x*.25,255,340)
	var span:=(rect.size.x-133.)/5.
	var w:=rect.size.x-side-12
	h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("121b23"))
	for i in 4: h.option("CITY"+str(i),Rect2(q+Vector2(i*span,0),Vector2(span-6,57)),G.TITLES[i],i==city)
	h.option("FIND",Rect2(q+Vector2(span*4,0),Vector2(span-6,57)),"Поиск",query)
	h.option("CLOSE",Rect2(x-125,q.y,125,57),"Назад")
	var area:=Rect2(q+Vector2(0,66),Vector2(w,rect.size.y-112))
	h.map_rect=area
	h.map_start=area.get_center()
	h.map_ppm=area.size.y/(2*h.map_range)
	board.show_area(city,area,h.map_center,h.map_range,deck,locks if city==3 else [])
	h.draw_texture_rect(board.get_texture(),area,false)
	used.clear()
	var accent:=preload("options.gd").accent()
	var rose:=area.position+Vector2(40,42)
	used.append(Rect2(rose-Vector2(38,38),Vector2(76,76)))
	h.draw_circle(rose,30,Glass.INK)
	var north:=Vector2.UP.rotated(board.yaw)
	arrow(h,rose,north,14.,Glass.PEARL)
	Glass.text(h,rose+24.*north-Vector2(8,0),"N",16,14,Glass.GOLD,true)
	var active: bool=city==current
	var c=h.chart if current>=0 else null
	if active:
		var on_deck: bool=deck<0 or absf(c.altitude-deck)<6.
		if on_deck:
			for i in range(1,c.gps.final_walk.size()):
				var a:=board.screen(c.gps.final_walk[i-1])
				var b:=board.screen(c.gps.final_walk[i])
				if a.is_finite() and b.is_finite(): c.map_line(h,area.grow(-4),a,b,accent.darkened(.28),4.)
			for i in range(1,c.gps.transfer.size()):
				var a:=board.screen(c.gps.transfer[i-1])
				var b:=board.screen(c.gps.transfer[i])
				if a.is_finite() and b.is_finite(): c.map_line(h,area.grow(-4),a,b,Glass.GOLD,4.)
			for i in range(1,c.route.size()):
				var a:=board.screen(c.route[i-1],board.focus_y)
				var b:=board.screen(c.route[i],board.focus_y)
				if a.is_finite() and b.is_finite():
					c.map_line(h,area.grow(-5),a,b,Color("102e3f"),8.)
					c.map_line(h,area.grow(-5),a,b,accent,4.)
			var p:=board.screen(c.eye,board.focus_y)
			if area.grow(-19).has_point(p):
				h.draw_circle(p,18,Glass.INK)
				arrow(h,p,Vector2.UP.rotated(board.yaw+c.bearing),14,MINT)
				used.append(Rect2(p-Vector2(19,19),Vector2(38,38)))
		if c.target.is_finite() and on_deck: mark(h,c.target,"pin",Glass.GOLD)
	if city==3 and deck<=0:
		for p in locks: mark(h,p,"close",Color("ff9777"))
	if selected and (not active or selected[1]!=c.target): mark(h,selected[1],"pin",accent)
	for item in places():
		if item[2]=="gallery" and h.map_range>180: continue
		if deck>=0 and item[3]!=deck: continue
		if item[2]!="district" and h.map_range>550: continue
		label(h,item[0],item[1],item[3],item[2]=="district")
	if active and h.map_range<105:
		for key in c.marks: label(h,key,c.marks[key],board.focus_y,false)
	if active:
		for box:Rect2 in feed.closures: mark(h,box.get_center(),"close",Color("ff9777"))
	var y:=area.end.y+24.
	var length:=pow(10.,floorf(log(115./h.map_ppm)/log(10.)))
	if length*h.map_ppm<37: length*=3
	h.draw_line(Vector2(q.x,y),Vector2(q.x+length*h.map_ppm,y),MINT,3)
	Glass.text(h,Vector2(q.x+length*h.map_ppm+9,y),str(length)+" м",90,17)
	Glass.text(h,Vector2(q.x+211,y),"GPS   •   Золото — переправы и линии   /   Синий — вода   /   Зелёный — сады",rect.size.x-211,16,Color("c0cece"))
	var rail:=Rect2(x-side,area.position.y,side,area.size.y)
	if query:
		results(h,rail)
		return
	Glass.text(h,rail.position+Vector2(4,19),selected[0] if selected else (c.goal_name if active else G.TITLES[city]),side-8,19,Glass.GOLD)
	var message: String="Обзор города"
	if not active and city==3: message=Glass.Words.O.tr2("Схема всех мостов","All bridge locations")
	if active:
		message="Коснитесь места"
		if c.target.is_finite(): message=c.gps.why if c.route.is_empty() else "%d м  ·  "%roundi(c.gps.metres)+(c.gps.advice if c.gps.advice else c.gps.cue)
	if notice: message=notice
	Glass.text(h,rail.position+Vector2(4,48),message,side-8,17,MINT)
	var rows: Array = [[["OUT","−"],["IN","+"],["FIT","Весь"]],[["TOP","3D" if board.flat else "План"],["ROT","↻ 30°"],["TILT","Угол"]]]
	if city in [1,2] and active: rows.append([["METHOD",["Пешком","Экспресс","Паром","Монорельс"][method]+"  ›"]])
	if city==3: rows.append([["DECK","Ярус   "+("все" if deck<0 else str(deck)+" м")]])
	if current>=0: rows.append([["HOME","Я"],["CLEAR","К заданию"]])
	if selected:
		var actions:=[["STAR","Убрать" if selected in saved("fav") else "Сохранить"]]
		if active: actions.push_front(["GO","Маршрут"])
		rows.append(actions)
	if current>=0 and h.scene.mission.completed and not c.aboard: rows.append([["TRAVEL","Атлас городов"]])
	var height:=minf(73.,(rail.size.y-68)/rows.size())
	for j in rows.size():
		var step:float=side/rows[j].size()
		for i in rows[j].size():
			var entry=rows[j][i]
			h.option(entry[0],Rect2(rail.position+Vector2(i*step,68+j*height),Vector2(step-4,height-5)),entry[1],entry[0]=="GO")

static func metres(route: PackedVector2Array) -> float:
	var distance:=0.
	for i in range(1,route.size()): distance+=route[i-1].distance_to(route[i])
	return distance

static func arrow(h,p:Vector2,d:Vector2,r:float,col:Color):
	var s:=d.orthogonal()*r*.68
	h.draw_colored_polygon(PackedVector2Array([p+r*d,p-r*d+s,p-r*d*.55,p-r*d-s]),col)

func mark(h,point: Vector2,key: String,color:Color):
	var p:=board.screen(point,board.focus_y)
	if not h.map_rect.grow(-18).has_point(p): return
	h.draw_circle(p,16,Glass.INK)
	Glass.icon(h,key,p,27,color)
	used.append(Rect2(p-Vector2(17,17),Vector2(34,34)))

func label(h,text:String,point:Vector2,y:float,major:bool):
	var p:=board.screen(point,y)
	if not h.map_rect.has_point(p): return
	text=Glass.Words.ui(text)
	var px:=20 if major else 16
	var width:=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+22
	var tag:=Rect2(p-Vector2(width*.5,15),Vector2(width,30))
	if not h.map_rect.grow(-5).encloses(tag): return
	for r in used:
		if tag.intersects(r): return
	used.append(tag.grow(4))
	Glass.panel(h,tag,false,9)
	Glass.text(h,p-Vector2(width*.5,0),text,width,px,Glass.GOLD if major else Glass.PEARL,true)

func saved(kind:String) -> Array:
	return history.get_value(str(city),kind,[])

func remember(kind:String):
	var entries:=saved(kind)
	if entries.has(selected):
		entries.erase(selected)
		if kind=="recent": entries.push_front(selected)
	else: entries.push_front(selected)
	if entries.size()>32: entries.resize(32)
	history.set_value(str(city),kind,entries)
	if history.save(path)!=OK: notice="Ошибка записи"

func results(h,r:Rect2):
	search.position=r.position
	search.size=Vector2(r.size.x,46)
	var names:=["Все места","Транспорт","Районы","Сохранённые","Недавние"]
	h.option("TAB",Rect2(r.position+Vector2(0,52),Vector2(r.size.x,48)),names[tab]+"  ›")
	var rows:=maxi(1,int((r.size.y-162)/52))
	visible_rows=[]
	var array: Array=places() if tab<3 else saved("fav" if tab==3 else "recent")
	for item in array:
		if tab==1 and item[2] not in ["train","ferry","lift"]: continue
		if tab==2 and item[2]!="district": continue
		if search.text.strip_edges().to_lower() in item[0].to_lower(): visible_rows.append(item)
	if visible_rows.is_empty(): Glass.text(h,r.position+Vector2(9,140),"Нет совпадений",r.size.x-18)
	page=clampi(page,0,maxi(0,ceili(float(visible_rows.size())/rows)-1))
	for j in rows:
		var i:=page*rows+j
		if i>=visible_rows.size(): break
		h.option("POI"+str(i),Rect2(r.position+Vector2(0,106+52*j),Vector2(r.size.x,48)),visible_rows[i][0])
	if page>0: h.option("PREV",Rect2(r.position.x,r.end.y-50,115,50),"‹")
	if (page+1)*rows<visible_rows.size(): h.option("NEXT",Rect2(r.end.x-115,r.end.y-50,115,50),"›")

func choose(h,key:String):
	notice=""
	if key.begins_with("CITY"):
		city=int(key.right(1))
		deck=-1
		selected=[]
		overview(h)
		page=0
	elif key.begins_with("POI"):
		selected=visible_rows[int(key.substr(3))]
		h.map_center=selected[1]
		h.map_range=74.
		deck=selected[3] if city==3 else -1
		query=false
	else:
		match key:
			"FIT": overview(h)
			"IN","OUT": h.map_range*=.65 if key=="IN" else 1.54
			"TOP": board.flat=not board.flat
			"ROT": board.yaw+=PI/6
			"TILT":
				board.flat=false
				board.pitch=board.pitch-16 if board.pitch>43 else 77.
			"HOME","CLEAR":
				city=current
				h.map_center=h.chart.eye
				h.map_range=104.
				board.yaw=0.
				board.pitch=73.
				selected=[]
				deck=-1
				if key=="CLEAR":
					h.chart.place_pin(h.scene,Vector2.INF)
					h.sync()
			"FIND": query=not query
			"TAB":
				tab=(tab+1)%5
				page=0
			"PREV": page-=1
			"NEXT": page+=1
			"DECK": deck=[0,32,64,-1][[-1,0,32,64].find(deck)]
			"STAR": remember("fav")
			"METHOD":
				method=(method+1)%3 if city==2 else (3 if method==0 else 0)
				if selected: navigate(h)
			"GO": navigate(h)
	search.visible=query
	limit(h)
	h.queue_redraw()

func navigate(h):
	if city!=current:
		notice="Смените город в Атласе"
		return
	h.chart.gps.select(selected[1],int(selected[3]),method)
	h.chart.place_pin(h.scene,selected[1])
	h.sync()
	remember("recent")

func handle(h,event) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if not h.map_rect.has_point(event.position): return false
			if fingers.is_empty():
				origin=event.position
				moved=false
			else: moved=true
			fingers[event.index]=event.position
		elif fingers.has(event.index):
			fingers.erase(event.index)
			if not event.canceled and not moved and origin.distance_to(event.position)<14.:
				var p:=board.ground(event.position)
				if G.LIMIT[city].has_point(p):
					selected=["%d  /  %d"%[p.x,p.y],p,"pin",maxi(0,deck)]
					query=false
					search.hide()
					notice=""
					if current==city: navigate(h)
		else: return false
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var prev:Vector2=fingers[event.index]
		var next:Vector2=prev+event.relative
		if fingers.size()==1:
			h.map_center+=board.ground(prev)-board.ground(next)
			moved=moved or next.distance_to(origin)>14.
		elif fingers.size()==2:
			var other:Vector2=fingers[fingers.keys()[1] if fingers.keys()[0]==event.index else fingers.keys()[0]]
			h.map_range*=maxf(30.,prev.distance_to(other))/maxf(30.,next.distance_to(other))
			board.yaw-=(prev-other).angle_to(next-other)
			board.pitch=clampf(board.pitch-event.relative.y*.08,30,84)
		fingers[event.index]=next
		limit(h)
	else: return false
	h.queue_redraw()
	return true
