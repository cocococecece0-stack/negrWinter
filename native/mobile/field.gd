extends Control
const DiskProfile = preload("res://native/release/profile.gd")
const Glass = preload("skin.gd")
const ICON := {"LOW":"down","LID":"use","VIEW":"look","JUMP":"jump","RUN":"run","BREAK":"hit","REWIND":"roll","SKY":"map","BAG":"bag","LOG":"book","PAUSE":"settings","USE":"use","CITY":"out","ATLAS":"map"}
const O=preload("../interface/options.gd")
var hub=preload("../interface/hub.gd").new()
const PREFS = "user://touch_controls.cfg"
const SCALE := [.94,1.,1.1]
const FADE := [.64,.82,1.]
var controller
var scene
var atlas
var paused_before:=false
var chart := preload("field_map.gd").new()
var sheet := ""
var pref := ConfigFile.new()
var mirror := false
var sense := 1
var scale_id := 1
var alpha_id := 2
var regions := {}
var safe := Rect2()
var tick := 0.
var stick_pos := Vector2.ZERO
var held_map := -1
var map_start := Vector2.ZERO
var map_previous := Vector2.ZERO
var map_center := Vector2.ZERO
var map_range := 104.
var map_rect := Rect2()
var map_ppm := 1.
var previous_mouse := Input.MOUSE_MODE_VISIBLE
var session := -2
var last_ride := false
var resized_for := Vector2.ZERO
var active_touch := -1
var selected := ""
var book
var case_box := Rect2()
var desktop := false
var phone_rect:=Rect2()
var phone_taps:={}

func _ready():
	scene = controller.get_parent()
	book = preload("res://native/campaign/field_book.gd").new(scene)
	O.load_once()
	mirror=bool(O.values.left)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	hub.host=self
	hub.field=true
	add_child(hub)
	resized.connect(layout)
	layout()

func layout():
	if not controller: return
	active_touch=-1
	phone_taps.clear()
	if atlas: atlas.dismiss()
	held_map=-1
	var screen := get_viewport_rect().size
	safe = Glass.bounds(screen)
	resized_for = screen
	var x := safe.end.x
	var y := safe.end.y
	var d := 94.*button_scale()
	stick_pos = Vector2(safe.position.x+121,y-122)
	var at := {"LOW":Vector2(safe.position.x+311,y-182),"RUN":Vector2(safe.position.x+311,y-62),"VIEW":Vector2(x-1.95*d,y-1.99*d),
		"JUMP":Vector2(x-.61*d,y-2.09*d),"BREAK":Vector2(x-3.18*d,y-.65*d),
		"REWIND":Vector2(x-1.96*d,y-.65*d),"USE":Vector2(x-.71*d,y-.71*d)}
	if O.values.layout:
		for k in ["USE","BREAK","JUMP","VIEW","REWIND"]: at[k].x-=24.*O.values.layout
	if mirror:
		stick_pos.x = safe.end.x-121
		for key in at: at[key].x = safe.position.x+x-at[key].x
	var row := ["SKY","BAG","LOG","PAUSE"]
	for i in 4: at[row[i]] = Vector2(x-45-(3-i)*93,safe.position.y+45)
	phone_rect=Rect2(x-89.,safe.position.y+98.,86.,86.)
	at.LID=Vector2(at.BREAK.x,at.VIEW.y)
	at.CITY = Vector2(x-45,safe.position.y+140)
	at.ATLAS = safe.position+Vector2(103,103)
	for key in at: controller.ACTIONS[key] = at[key]/screen
	controller.reset_touches()
	queue_redraw()

func button_scale()->float:
	return O.scale()

func diameter(key: String) -> float:
	if key=="ATLAS": return 200.
	if key in ["SKY","BAG","LOG","PAUSE","CITY"]: return 86.
	return button_scale()*(129. if key=="USE" else 94.)

func available(key: String) -> bool:
	if scene.mission==null: return true
	if scene.districts.country.driving():
		if key=="USE": return absf(scene.districts.country.tour.car.velocity)<.35
		return key in ["VIEW","RUN","JUMP","PAUSE","ATLAS"]
	if key=="LOW": return not chart.aboard and not controller.player.passenger and controller.player.is_physics_processing()
	if key=="LID": return not chart.cover.is_empty() and not chart.aboard
	if key=="USE": return not chart.door.is_empty()
	if key=="BREAK": return chart.can_break
	if key=="REWIND": return chart.can_rewind
	if key=="CITY": return false # Pause sheet owns the exit command.
	if chart.aboard: return key in ["LOG","BAG","PAUSE"]
	return true

func sync(arrival := false):
	if not scene or scene.mission==null or not scene.districts: return
	chart.sync(scene,book)
	var city=scene.districts
	if city.bus.riding:
		chart.aboard=true
		chart.door=""
		chart.can_break=false
		chart.status=city.status()
		book.action=""
	if city.journey.controls_time() or city.journey.machine(): chart.can_rewind=true
	if session!=chart.region or last_ride!=chart.aboard:
		# Walking between Morozov districts changes the map label, not the finger owners.
		var walking: bool = (not arrival and not last_ride and not chart.aboard
			and session>=0 and session<8 and chart.region>=0 and chart.region<8)
		if session!=-2 and not walking and not scene.districts.country.driving(): controller.reset_touches()
		session = chart.region
		preload("../interface/session.gd").remember(scene,session)
		last_ride = chart.aboard
	queue_redraw()

func _process(dt):
	if atlas: atlas.pad_tick(self,dt)
	if O.values.calm and scene.player and scene.player.viewmodel and sheet=="":
		scene.player.viewmodel.sway*=.2
		scene.player.viewmodel.landing*=.4
	if controller.finished or not visible or (desktop and not scene.districts): return
	if sheet!="": return
	tick-=dt
	if tick<=0:
		tick=.12
		sync()

func _draw():
	if not is_instance_valid(controller) or controller.finished or scene.mission==null: return
	regions.clear()
	if hub.visible: return
	if sheet!="":
		self_modulate.a = 1.
		_draw_sheet()
		return
	self_modulate.a = O.alpha()
	Glass.tile(self,phone_rect.get_center(),"phone","Телефон",not phone_taps.is_empty())
	case_box = Rect2()
	if not scene.districts.country.driving() and not book.tip.is_empty():
		case_box = Rect2(safe.end-Vector2(328,365),Vector2(324,87))
		if mirror: case_box.position.x=safe.position.x+4
		Glass.panel(self,case_box,true)
		Glass.icon(self,"talk" if book.action=="DIALOG" else "paper",case_box.position+Vector2(29,43),38)
		Glass.text(self,case_box.position+Vector2(55,28),("Y   " if desktop else "")+book.tip.get_slice(" · ",0),255,19)
		Glass.text(self,case_box.position+Vector2(55,58),book.subtitle(),255,17,Glass.GOLD)
	var wheel=scene.districts.country.tour if scene.districts.country.driving() else null
	if wheel:
		Glass.gauge(self,safe.position+Vector2(safe.size.x*.5,safe.size.y-86),wheel.car.velocity,wheel.car.velocity<0.)
	if desktop:
		if wheel: Glass.text(self,safe.position+Vector2(16,45),"GT  ·  WASD   Shift   Space   X   E",420,19)
		if chart.pin.is_finite() or chart.overland.destination.is_finite():
			var box:=Rect2(safe.end.x-356,safe.position.y,346,66)
			Glass.panel(self,box)
			Glass.text(self,box.position+Vector2(19,33),chart.gps.why if chart.route.is_empty() else "GPS    %d м     "%roundi(chart.gps.metres)+chart.gps.cue,310,19,O.accent())
		return
	var p := safe.position
	var cp := p+Vector2(103,103)
	chart.draw(self,cp,100.,chart.eye,chart.span)
	var distance := "" if not chart.target.is_finite() else "   ·   %d м"%roundi(chart.eye.distance_to(chart.target))
	if chart.target.is_finite():
		distance = "   ·   "+(chart.gps.why if chart.route.is_empty() else "%d м  "%roundi(chart.gps.metres)+chart.gps.cue)
	var label := chart.chapter
	var subtitle := chart.goal_name
	var title := O.tr2("Курьер   ·   ","Courier   ·   ")+Glass.Words.ui(label)
	var progress: float = (scene.mission.stage+1)/4.
	if scene.districts.active:
		var city = scene.districts
		progress = String.num_uint64(city.signals,2).count("1")/8.
		if city.aurelia: progress = city.chapter.stage/3.
		if city.xinhai: progress = (city.canal.step+String.num_uint64(city.line.grid,2).count("1"))/6.
		if city.night_city: progress = city.night_city.progress/4.
	if chart.gps.advice!="" and (chart.pin.is_finite() or chart.overland.destination.is_finite()): label=chart.gps.advice
	if scene.world.save_failed: subtitle = "Ошибка записи"
	if chart.aboard:
		Glass.panel(self,Rect2(p+Vector2(214,10),Vector2(469,114)))
		var mode:String=scene.districts.journey.ticket.get("route","lift")
		if scene.districts.country.rail.riding: mode="express"
		var tags:={"relay_bus":"Автобус","ferry":"Паром","exchange":"Монорельс","express":"Экспресс","tower":"Башенный лифт","lift":"Лифт"}
		Glass.icon(self,"rail" if mode in ["exchange","express"] else "out",p+Vector2(254,56),48,O.accent())
		Glass.text(self,p+Vector2(291,44),tags[mode]+"   ·   "+chart.chapter,380,19)
		Glass.text(self,p+Vector2(291,87),chart.status.get_slice("\n",1) if "\n" in chart.status else "Возврат на платформу",382,17,Glass.GOLD)
	else:
		var mode:=O.tr2("Пешком","Walk")
		if wheel or chart.gps.method==4 and chart.world_route: mode="GT"
		Glass.player(self,p+Vector2(214,4),title,progress,subtitle,(mode+distance) if distance!="" else label)
		Glass.stick(self,stick_pos,controller.stick_radius(size),controller.stick)
	for key in controller.ACTIONS:
		if key=="ATLAS" or not available(key): continue
		var pos: Vector2 = size*controller.ACTIONS[key]
		var icon: String = ICON[key]
		if wheel and key=="USE": icon="out"
		if wheel and key in ["JUMP","RUN"]:
			Glass.disc(self,pos,diameter(key)*.94,"glass",controller.touches.values().has(key),false)
			Glass.text(self,pos-Vector2(48,0),"Тормоз" if key=="JUMP" else "Турбо",96,17,Glass.PEARL,true)
			continue
		if key in ["BAG","LOG","PAUSE"]:
			Glass.tile(self,pos,icon,{"BAG":"Вещи","LOG":"Журнал","PAUSE":"Пауза"}[key],controller.touches.values().has(key))
			continue
		if key=="SKY" and not scene.districts.active: icon="sky"
		if key=="LOW":
			Glass.disc(self,pos,diameter(key)*.94,"",controller.player.crouched)
			Glass.text(self,pos-Vector2(44,0),"Встать" if controller.player.crouched else "Присесть",88,16,Glass.PEARL,true)
			continue
		if key=="LID":
			Glass.disc(self,pos,diameter(key),"glass",controller.touches.values().has(key),false)
			Glass.text(self,pos-Vector2(44,0),chart.cover.get_slice(" ",0),88,16,Glass.GOLD,true)
			continue
		if key=="USE":
			if "Поговорить" in chart.door: icon="talk"
			var edge: float = size.x*controller.ACTIONS.VIEW.x
			var rx := edge+67. if mirror else edge-335.
			var box := Rect2(rx,pos.y-(236. if chart.cover!="" else 169.),268,65)
			Glass.panel(self,box,true)
			Glass.text(self,box.position+Vector2(8,32),chart.door,252,17,Glass.PEARL,true)
		Glass.disc(self,pos,diameter(key)*.94,icon,controller.touches.values().has(key),key=="USE")
		if key=="LOG" and book.unread: draw_circle(pos+Vector2(29,-29),7.,Glass.GOLD)

func extra():
	sync()
	if book.action=="DIALOG": open("DIALOG")
	elif book.action!="":
		book.choose(self,book.action)
		sync()

func open(name_: String):
	phone_taps.clear()
	if name_ in ["LOG","BAG"]:
		hub.open("items" if name_=="BAG" else "people")
		return
	if name_=="FIELD_NOTES": name_="LOG"
	scene.get_node("MissionHUD").crosshair.hide()
	controller.reset_touches()
	active_touch = -1
	held_map = -1
	if sheet=="":
		sync()
		paused_before=get_tree().paused
		previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = true
	if atlas:
		atlas.dispose()
		atlas=null
	if name_ in ["ATLAS","PAUSE"]:
		atlas=preload("../interface/atlas.gd").new()
		atlas.start(self)
		atlas.pause_entry=true
	if name_ in ["LOG","BAG"]: book.page=book.index
	sheet = "PAUSE" if name_=="SYSTEM" else name_
	regions.clear()
	queue_redraw()

func close():
	if sheet=="LINE": book.dismiss()
	if sheet=="": return
	if atlas:
		atlas.dispose()
		atlas=null
	sheet = ""
	get_tree().paused = paused_before
	Input.mouse_mode = previous_mouse
	controller.reset_touches()
	regions.clear()
	active_touch = -1
	held_map = -1
	tick = 0
	queue_redraw()

func _exit_tree():
	if atlas: atlas.dismiss()
	if sheet!="": get_tree().paused = paused_before

func option(key:String, rect:Rect2, text:String, active:=false):
	regions[key]=rect
	Glass.action(self,key,rect,text,active)

func _draw_sheet():
	if atlas:
		atlas.draw(self)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("090e13ad"))
	var panel_size := Vector2(minf(safe.size.x,1000.),minf(640.,safe.size.y))
	var q := safe.get_center()-panel_size*.5
	var w := panel_size.x
	Glass.panel(self,Rect2(q,panel_size),false,27)
	draw_rect(Rect2(q+Vector2(25,90),Vector2(w-50,1)),Color("dbca9b71"))
	var title: String = {"BAG":"ПРЕДМЕТЫ","LOG":"ЖУРНАЛ","PAUSE":"ПАУЗА","ATLAS":"МЕСТНАЯ КАРТА","RESTORE":"КОНТРОЛЬНАЯ ТОЧКА","SECTOR":"ОТКАТ СЕКТОРА"}.get(sheet,"КУРЬЕР")
	Glass.text(self,q+Vector2(33,46),Glass.Words.ui(title)+"    /    "+Glass.Words.ui(chart.chapter),w-192,23,Glass.GOLD)
	option("CLOSE",Rect2(q+Vector2(w-132,3),Vector2(116,86)),"Назад")
	if sheet in ["SECTOR","RESTORE"]:
		Glass.text(self,q+Vector2(44,172),"Вернуть состояние объектов? Изменения после контрольной точки будут потеряны.",w-88,19)
		option("YES",Rect2(q+Vector2(44,255),Vector2(345,96)),"Восстановить",true)
		option("PAUSE",Rect2(q+Vector2(411,255),Vector2(296,96)),"Отмена")
		return
	if sheet=="PAUSE":
		var labels := ["Продолжить","Вещи","Журнал","Настройки","Телефон","В Час прилива","Мир и Откат"]
		var keys := ["CLOSE","ITEMS","PEOPLE","OPTIONS","PHONE","CITY","WORLD_OPS"]
		var cell := (w-60.)/3.
		for i in keys.size():
			if chart.aboard and i>=5: continue
			option(keys[i],Rect2(q+Vector2(25+(i%3)*cell,116+floori(i/3.)*111),Vector2(cell-10,96)),labels[i],i==0)
		Glass.text(self,q+Vector2(28,485),"Откат возвращает последнее изменение выбранного предмета.",w-286,19,Glass.GOLD)
		Glass.text(self,q+Vector2(28,525),"Откат сектора возвращает изменения всех предметов с контрольной точки.",w-286,18)
		return
	book.draw_page(self,q,w,sheet)
func choose(key: String):
	if key in ["SYSTEM","PAUSE"]:
		open("SYSTEM")
		return
	if atlas and key in ["OPTIONS","SAVE","SECTOR","RESTORE"]: open("SYSTEM")
	if atlas and key not in ["TRAVEL","CLOSE"]:
		atlas.choose(self,key)
		return
	match key:
		"CLOSE": close()
		"OPTIONS","WORLD_OPS":
			hub.open("settings")
			if key=="WORLD_OPS": hub.surface.choose("world_ops")
		"ITEMS","PEOPLE","PHONE": hub.open(key.to_lower())
		"CITY":
			close()
			scene.call_deferred("return_to_city")
		"LEFT": mirror = not mirror
		"SENSE": sense=(sense+1)%3
		"SIZE": scale_id=(scale_id+1)%3
		"ALPHA": alpha_id=(alpha_id+1)%3
		"TRAVEL":
			close()
			scene.transit.toggle()
		"SAVE":
			scene.world.create_checkpoint()
			close()
		"RESTORE","SECTOR","PAUSE": open(key)
		"YES":
			if sheet=="RESTORE": scene.world.restore_checkpoint()
			else: scene.structure.rewind_all()
			close()
		_:
			if book: book.choose(self,key)
	if key in ["LEFT","SENSE","SIZE","ALPHA"]:
		for entry in [["stick_on_right",mirror],["sensitivity",sense],["alpha",alpha_id],["size",scale_id]]:
			pref.set_value("touch",entry[0],entry[1])
		if not scene.sandbox_run: DiskProfile.write(pref,PREFS)
		layout()
	queue_redraw()

func _input(event):
	if hub.visible: return
	if desktop and sheet=="" and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not controller.finished and scene.transit and not scene.transit.opened:
		scene.player.apply_look(event.relative*O.axis())
		get_viewport().set_input_as_handled()
		return
	if not scene.mission or controller.finished or not scene.transit or scene.transit.opened: return
	if atlas and atlas.gamepad(self,event):
		get_viewport().set_input_as_handled()
		return
	if atlas and event is InputEventKey:
		if atlas.keyboard(self,event):
			get_viewport().set_input_as_handled()
			return
		if atlas.search.has_focus(): return
	if event is InputEventKey and event.pressed and not event.echo:
		if sheet!="":
			if event.keycode==KEY_ESCAPE: close()
			elif sheet=="LINE" and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_ENTER]:
				var k := "KEEP" if event.keycode==KEY_ENTER else "CH"+str(event.keycode-KEY_1)
				if regions.has(k): choose(k)
			elif event.keycode in [KEY_1,KEY_2] and sheet=="DIALOG" and book.stage==0:
				choose("ACCEPT"+str(event.keycode-KEY_1))
		elif event.keycode==KEY_Y: extra()
		elif event.keycode in [KEY_N,KEY_J,KEY_I,KEY_F2]:
			hub.open({KEY_N:"phone",KEY_J:"people",KEY_I:"items",KEY_F2:"settings"}[event.keycode])
		elif event.keycode in [KEY_J,KEY_I,KEY_TAB,KEY_ESCAPE] and not (event.keycode==KEY_TAB and scene.debug_panel.visible):
			open({KEY_J:"LOG",KEY_I:"BAG",KEY_TAB:"ATLAS",KEY_ESCAPE:"PAUSE"}[event.keycode])
		else: return
		get_viewport().set_input_as_handled()
	if sheet=="": return
	if atlas and atlas.search.visible and event is InputEventMouse and atlas.search.get_rect().has_point(event.position): return
	if event is InputEventMouseMotion and atlas and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		atlas.orbit(self,event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and atlas and event.pressed and map_rect.has_point(event.position):
			atlas.zoom_at(self,event.position,.8 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.25)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var tap := InputEventScreenTouch.new()
			tap.position=event.position
			tap.pressed=event.pressed
			handle(tap)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and atlas and atlas.fingers.has(0):
		var pan := InputEventScreenDrag.new()
		pan.relative=event.relative
		handle(pan)
		get_viewport().set_input_as_handled()

func handle(event):
	if hub.visible: return true
	if sheet=="":
		if event is InputEventScreenDrag and phone_taps.has(event.index):
			if event.position.distance_to(phone_taps[event.index])>18.: phone_taps[event.index]=Vector2.INF
			return true
		if event is InputEventScreenTouch:
			if event.pressed and not event.canceled and phone_rect.has_point(event.position) and not controller.touches.has(event.index):
				phone_taps[event.index]=event.position
				queue_redraw()
				return true
			if phone_taps.has(event.index):
				var start:Vector2=phone_taps[event.index]
				phone_taps.erase(event.index)
				if not event.canceled and phone_rect.has_point(event.position) and event.position.distance_to(start)<18.:
					phone_taps.clear()
					hub.open("phone")
				queue_redraw()
				return true
		if event is InputEventScreenDrag and event.index==controller.look_index:
			scene.player.apply_look(event.relative*O.axis()*1.35*[.67,1.,1.42][sense])
			if O.values.calm: scene.player.viewmodel.sway*=.15
			return true
		if event is InputEventScreenTouch and event.pressed:
			for k in ["JUMP","USE","REWIND","BREAK"]:
				if scene.mission and available(k) and event.position.distance_to(size*controller.ACTIONS[k])<=diameter(k)*.5: O.feedback()
		return false
	if atlas:
		if event is InputEventScreenTouch and event.pressed and not event.canceled and active_touch!=-1 and active_touch!=event.index:
			active_touch=-1
			selected=""
		if event is InputEventScreenTouch and event.pressed and atlas.search.visible and atlas.search.get_rect().has_point(event.position) and not atlas.fingers.has(event.index):
			atlas.search.grab_focus()
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_show(atlas.search.text,atlas.search.get_global_rect())
			return true
		if atlas.handle(self,event): return true
		if not atlas.fingers.is_empty(): return true
	if not event is InputEventScreenTouch: return true
	if event.pressed and not event.canceled:
		if active_touch!=-1: return true
		active_touch = event.index
		map_previous = event.position
		selected = ""
		for k in regions:
			if regions[k].has_point(event.position): selected=k
	elif active_touch==event.index:
		active_touch = -1
		var tap: bool = not event.canceled and map_previous.distance_to(event.position)<18.
		if tap and regions.has(selected) and regions[selected].has_point(event.position): choose(selected)
	return true

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: phone_taps.clear()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if atlas: atlas.dismiss()
		active_touch=-1
		held_map=-1
		selected=""
