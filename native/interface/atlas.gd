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
const Basin=preload("../country/geo.gd")
var wide:=true
var world_pick:=Vector2.INF
var zoom_tween:Tween
var chosen_city:=-1
var hovered:=""
var base_radius:=0.
var pause_entry:=false
var moved_px:=0.
var query_hits:=[]
const Options=preload("options.gd")

func cancel_focus():
	if search and search.has_focus(): search.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): DisplayServer.virtual_keyboard_hide()

func cancel_motion():
	if zoom_tween:
		zoom_tween.kill()
		zoom_tween=null
	fingers.clear()
	hovered=""
	moved=true
	moved_px=0.

func dismiss():
	cancel_motion()
	cancel_focus()

func shift() -> Vector2:
	return Vector2.ZERO if wide else Basin.xz(Basin.SHIFT[city])

func position(h) -> Vector2:
	return h.map_center+shift()

# Snapshot-independent inverse of the atlas orthographic projection. Draw may
# be one frame behind a pair of iOS events, so never read stale camera rays.
func unproject(h,p:Vector2) -> Vector2:
	var mid:=position(h)
	var u:Vector2=(p-h.map_rect.get_center())*(2.*h.map_range/maxf(1.,h.map_rect.size.y))
	var tilt:=PI*.5 if board.flat else deg_to_rad(board.pitch)
	var plan:=Vector2(u.x,u.y/sin(tilt)).rotated(-board.yaw)
	var q:=mid+plan
	if wide and not board.flat:
		var axis:=Vector2.DOWN.rotated(-board.yaw)/tan(tilt)
		var elevation:=Board.datum(mid,h.map_range)
		for i in 5: q=mid+plan+axis*(maxf(Basin.SEA,Basin.surface(q))-elevation)
	return q

func anchor(h,a:Vector2,b:Vector2,scale:float,angle:float):
	var point:=unproject(h,a)
	h.map_range=clampf(h.map_range*scale,14.,9500.)
	board.yaw=wrapf(board.yaw+angle,-PI,PI)
	for i in 3:
		h.map_center+=point-unproject(h,b)
		limit(h)

func zoom_at(h,at:Vector2,scale:float):
	cancel_motion()
	anchor(h,at,at,scale,0.)
	h.queue_redraw()

func keyboard(h,e:InputEventKey) -> bool:
	if not e.pressed: return false
	if search.has_focus():
		if e.keycode==KEY_ESCAPE:
			choose(h,"FIND")
			return true
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER] and visible_rows:
			choose(h,"POI0")
			return true
		return false
	match e.keycode:
		KEY_F: choose(h,"FIND")
		KEY_HOME: choose(h,"HOME" if current>=0 else "FIT")
		KEY_N: choose(h,"NORTH")
		KEY_0,KEY_KP_0: choose(h,"FIT")
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: choose(h,"IN")
		KEY_MINUS,KEY_KP_SUBTRACT: choose(h,"OUT")
		KEY_T: choose(h,"TOP")
		KEY_R: choose(h,"ROT")
		KEY_DELETE,KEY_BACKSPACE:
			if current>=0: choose(h,"CLEAR")
		KEY_ENTER,KEY_KP_ENTER:
			if current>=0 and world_pick.is_finite(): choose(h,"WAY")
			elif current>=0 and selected: navigate(h)
		KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
			var v:=Vector2(int(e.keycode==KEY_RIGHT)-int(e.keycode==KEY_LEFT),int(e.keycode==KEY_DOWN)-int(e.keycode==KEY_UP))
			anchor(h,h.map_start,h.map_start-v*67.,1.,0.)
			h.queue_redraw()
		_: return false
	return true

func orbit(h,event):
	if not fingers.is_empty(): return
	board.yaw=wrapf(board.yaw+event.relative.x*.008,-PI,PI)
	if not Options.values.calm and not board.flat: board.pitch=clampf(board.pitch-event.relative.y*.2,43.,84.)
	h.queue_redraw()

func fit(h):
	wide=true
	h.map_center=Basin.WORLD.get_center()
	h.map_range=Basin.WORLD.size.y*.536
	board.yaw=0.
	board.pitch=63.
	chosen_city=-1
	selected=[]
	query=false

func world_marks(h,area:Rect2,c):
	if c:
		var reach=h.scene.districts.country
		var v:Vector3=reach.current()
		var pos:=board.screen(Basin.xz(v),v.y)
		if area.grow(-13).has_point(pos):
			h.draw_circle(pos,16,Glass.INK)
			arrow(h,pos,Vector2.UP.rotated(board.yaw+c.bearing),13,MINT)
			used.append(Rect2(pos-Vector2.ONE*17.,Vector2.ONE*34.))
		var route:PackedVector2Array=c.overland.world
		for j in range(1,route.size()):
			var a:=board.screen(route[j-1],Basin.height(route[j-1]))
			var b:=board.screen(route[j],Basin.height(route[j]))
			c.map_line(h,area.grow(-4),a,b,Glass.GOLD,4.)
		if not world_pick.is_finite() and c.overland.destination.is_finite(): world_pick=c.overland.destination
	for i in 4:
		var centre:Vector2=Basin.CITY[i].get_center()
		if h.map_range>420.:
			label(h,G.TITLES[i],centre,Basin.SHIFT[i].y,true)
		if h.map_range<3300.:
			for item in G.poi(i):
				if item[2]=="district": label(h,item[0],item[1]+Basin.xz(Basin.SHIFT[i]),item[3]+Basin.SHIFT[i].y,false)
	for i in [0,1,2,3,4,6,7,8,9,10]:
		var path:=Basin.tracks[i]
		var pt:=path[path.size()/2] if i<5 else path[-1]
		if h.map_range<3600. or i in [0,1,6,8]: label(h,Basin.LANDMARKS[i],Basin.xz(pt),pt.y,false)
	if world_pick.is_finite():
		var tag:=board.screen(world_pick,Basin.height(world_pick))
		if area.grow(-14).has_point(tag): Glass.icon(h,"pin",tag,29,Glass.GOLD)

func change_scale(h,factor:float):
	if zoom_tween: zoom_tween.kill()
	var initial:float=h.map_range
	if preload("options.gd").values.calm:
		h.map_range*=factor
		limit(h)
		return
	zoom_tween=h.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	zoom_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	zoom_tween.tween_method(func(t:float):
		h.map_range=t
		limit(h)
		h.queue_redraw(),initial,initial*factor,.2)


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
	Basin.prepare()
	fit(h)
	if preview: return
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
	dismiss()
	board.queue_free()
	search.queue_free()

func overview(h):
	wide=false
	var box: Rect2=G.LIMIT[city]
	h.map_center=box.get_center()
	h.map_range=maxf(box.size.y,box.size.x*h.map_rect.size.y/maxf(1.,h.map_rect.size.x))*.59
	board.yaw=0.
	board.pitch=67.
	base_radius=h.map_range

func limit(h):
	# Never clamp to the local streets before converting back to world.
	var q:=position(h)
	var index:=Basin.inside(q)
	if wide:
		if index>=0 and h.map_range<=168. and Basin.margin(q,index)<-10.:
			city=index
			wide=false
			base_radius=0.
			h.map_center=q-shift()
			deck=selected[3] if selected and chosen_city==city and city==3 else -1
	elif index!=city or h.map_range>maxf(184.,base_radius*1.01):
		wide=true
		h.map_center=q
		base_radius=0.
	if wide:
		h.map_center=h.map_center.clamp(Basin.WORLD.position,Basin.WORLD.end)
	h.map_range=clampf(h.map_range,14.,9500.)

func draw(h):
	var rect: Rect2=h.safe
	var q:=rect.position
	var x:=rect.end.x
	var side:=clampf(rect.size.x*.25,255,340)
	var span:=(rect.size.x-133.)/5.
	var w:=rect.size.x-side-12
	h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("121b23"))
	span=(rect.size.x-133.)/6.
	h.option("FIT",Rect2(q,Vector2(span-6,57)),"Весь мир",wide)
	for i in 4: h.option("CITY"+str(i),Rect2(q+Vector2((i+1)*span,0),Vector2(span-6,57)),G.TITLES[i],not wide and i==city)
	h.option("FIND",Rect2(q+Vector2(span*5,0),Vector2(span-6,57)),"Поиск",query)
	h.option("CLOSE",Rect2(x-125,q.y,125,57),"Назад")
	var area:=Rect2(q+Vector2(0,66),Vector2(w,rect.size.y-112))
	h.map_rect=area
	h.map_start=area.get_center()
	h.map_ppm=area.size.y/(2*h.map_range)
	board.show_area(5 if wide else city,area,h.map_center,h.map_range,-1 if wide else deck,locks if city==3 and not wide else [])
	h.draw_texture_rect(board.get_texture(),area,false)
	used.clear()
	query_hits.clear()
	var accent:=preload("options.gd").accent()
	var rose:=area.position+Vector2(40,42)
	used.append(Rect2(rose-Vector2(38,38),Vector2(76,76)))
	h.draw_circle(rose,30,Glass.INK)
	var north:=Vector2.UP.rotated(board.yaw)
	arrow(h,rose,north,14.,Glass.PEARL)
	Glass.text(h,rose+24.*north-Vector2(8,0),"N",16,14,Glass.GOLD,true)
	var active: bool=not wide and city==current
	var c=h.chart if current>=0 else null
	if wide: world_marks(h,area,c)
	else:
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
	Glass.text(h,rail.position+Vector2(4,19),selected[0] if selected else (c.goal_name if active else ("Четыре города" if wide else G.TITLES[city])),side-8,19,Glass.GOLD)
	var message: String="Обзор города"
	if not active and city==3: message=Glass.Words.O.tr2("Схема всех мостов","All bridge locations")
	if active:
		message="Коснитесь места"
		if c.target.is_finite(): message=c.gps.why if c.route.is_empty() else "%d м  ·  "%roundi(c.gps.metres)+(c.gps.advice if c.gps.advice else c.gps.cue)
	if wide:
		message="Выберите дорогу или район"
		if c and c.overland.destination.is_finite(): message=c.gps.why if c.overland.world.is_empty() else "%d м · по дорогам"%roundi(c.gps.metres)
	if notice: message=notice
	Glass.text(h,rail.position+Vector2(4,48),message,side-8,17,MINT)
	var rows: Array = [[["OUT","−"],["IN","+"],["CENTER","Центр"]],[["TOP","3D" if board.flat else "План"],["ROT","↻ 30°"],["TILT","Угол"]]]
	if city in [1,2] and active: rows.append([["METHOD",["Пешком","Экспресс","Паром","Монорельс"][method]+"  ›"]])
	if city==3 and not wide: rows.append([["DECK","Ярус   "+("все" if deck<0 else str(deck)+" м")]])
	if current>=0: rows.append([["HOME","Я"],["CLEAR","К заданию"]])
	if wide and world_pick.is_finite() and current>=0 and h.scene.districts.active:
		rows.append([["WAY","Проложить путь"]])
	if selected and not wide:
		var actions:=[["STAR","Убрать" if selected in saved("fav") else "Сохранить"]]
		if active: actions.push_front(["GO","Маршрут"])
		rows.append(actions)
	if current>=0 and h.scene.mission.completed and not c.aboard and not h.scene.districts.country.driving():
		var actions:=[["TRAVEL","Переезд"]]
		if h.scene.districts.active and current!=3: actions.append(["GT","Вызвать GT"])
		rows.append(actions)
	if pause_entry: rows.append([["SYSTEM","Меню паузы"]])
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
	cancel_motion()
	notice=""
	if key.begins_with("CITY"):
		city=int(key.right(1))
		deck=-1
		selected=[]
		overview(h)
		page=0
	elif key.begins_with("POI"):
		wide=false
		selected=visible_rows[int(key.substr(3))]
		chosen_city=city
		base_radius=0.
		h.map_center=selected[1]
		h.map_range=74.
		deck=selected[3] if city==3 else -1
		query=false
	else:
		match key:
			"FIT": fit(h)
			"NORTH": board.yaw=0.
			"CENTER":
				if wide: fit(h)
				else: overview(h)
			"GT":
				if h.scene.districts.country.call_car():
					h.sync()
					h.close()
					return
				notice="Выйдите на свободную дорогу"
			"WAY":
				h.chart.overland.select(h.scene,world_pick,"Межгород")
				h.sync()
			"IN","OUT": change_scale(h,.65 if key=="IN" else 1.54)
			"TOP": board.flat=not board.flat
			"ROT": board.yaw+=PI/6
			"TILT":
				board.flat=false
				board.pitch=board.pitch-16 if board.pitch>43 else 77.
			"HOME","CLEAR":
				base_radius=0.
				city=current
				wide=h.scene.districts.country.outside
				h.map_center=Basin.xz(h.scene.districts.country.current()) if wide else h.chart.eye
				h.map_range=104.
				board.yaw=0.
				board.pitch=73.
				selected=[]
				deck=-1
				if key=="CLEAR":
					world_pick=Vector2.INF
					h.chart.overland.select(h.scene,Vector2.INF,"")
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
	if not query: cancel_focus()
	elif key=="FIND": search.grab_focus()
	limit(h)
	h.queue_redraw()

func navigate(h):
	if city!=current:
		notice="Смените город в Атласе"
		return
	if h.chart.overland.destination.is_finite(): h.chart.overland.select(h.scene,Vector2.INF,"")
	h.chart.gps.select(selected[1],int(selected[3]),method)
	h.chart.place_pin(h.scene,selected[1])
	h.sync()
	remember("recent")

func pick(h,at:Vector2):
	for tag in query_hits:
		if tag[0].has_point(at):
			choose(h,tag[1])
			return
	var q:=unproject(h,at)
	if not Basin.WORLD.has_point(q): return
	query=false
	search.hide()
	notice=""
	cancel_focus()
	if wide:
		world_pick=q
		selected=[]
		if current>=0 and h.scene.districts.active:
			h.chart.overland.select(h.scene,q,"Метка")
			h.sync()
	else:
		var p:=q-shift()
		if not G.LIMIT[city].has_point(p): return
		chosen_city=city
		selected=["%d  /  %d"%[p.x,p.y],p,"pin",maxi(0,deck)]
		if current==city: navigate(h)

func handle(h,event) -> bool:
	if event is InputEventScreenTouch:
		if event.canceled:
			if not fingers.has(event.index): return false
			cancel_motion()
		elif event.pressed:
			if not h.map_rect.has_point(event.position): return false
			if fingers.is_empty():
				cancel_motion()
				cancel_focus()
				origin=event.position
				moved=false
			else: moved=true
			fingers[event.index]=event.position
		elif fingers.has(event.index):
			fingers.erase(event.index)
			if fingers.is_empty() and not moved and origin.distance_to(event.position)<12. and h.map_rect.has_point(event.position):
				pick(h,event.position)
		else: return false
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var prev:Vector2=fingers[event.index]
		var next:Vector2=prev+event.relative
		moved_px+=event.relative.length()
		moved=moved or moved_px>10.
		if fingers.size()==1:
			anchor(h,prev,next,1.,0.)
		elif fingers.size()==2:
			var other:Vector2=fingers[fingers.keys()[1] if fingers.keys()[0]==event.index else fingers.keys()[0]]
			var d:=prev.distance_to(other)
			var e:=next.distance_to(other)
			var turn:float=(prev-other).angle_to(next-other) if minf(d,e)>44. else 0.
			anchor(h,(prev+other)*.5,(next+other)*.5,maxf(40.,d)/maxf(40.,e),turn)
		fingers[event.index]=next
	else: return false
	h.queue_redraw()
	return true
