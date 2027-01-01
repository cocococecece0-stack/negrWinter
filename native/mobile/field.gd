extends Control
const Glass = preload("skin.gd")
const Instruments=preload("../flight/instruments.gd")
const DrivingHUD=preload("driving_hud.gd")
const ICON := {"LOW":"down","LID":"use","VIEW":"look","JUMP":"jump","RUN":"run","BREAK":"hit","REWIND":"roll","SKY":"map","BAG":"bag","LOG":"book","PAUSE":"settings","USE":"use","CITY":"out","ATLAS":"map"}
const Readout=preload("../interface/hud/readout.gd")
const O=preload("../interface/options.gd")
const Town=preload("../interface/geography.gd")
const Geo=preload("../country/geo.gd")
var hub=preload("../interface/hub.gd").new()
var controller
var scene
var atlas
var paused_before:=false
var chart := preload("field_map.gd").new()
var sheet := ""
var mirror := false
var sense := 1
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
var drive_layout:={}
var drive_active:=false
var drive_reverse:=false
var drive_exit_blocked:=0
var drive_previous_actions:={}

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
	drive_layout=DrivingHUD.layout(safe,mirror,bool(O.values.analog),false,O.scale(),O.values.layout)
	resized_for = screen
	var x := safe.end.x
	var y := safe.end.y
	var u:=hud_unit()
	var k:=u*button_scale()
	stick_pos=Vector2(safe.position.x+115.*u,y-122.*u)
	var at:={"LOW":Vector2(safe.position.x+248.*u,y-36.*k),"RUN":Vector2(safe.position.x+221.*u,y-194.*k),
		"VIEW":Vector2(x-222.*k,y-204.*k),"JUMP":Vector2(x-46.*k,y-224.*k),
		"BREAK":Vector2(x-141.*k,y-224.*k),"REWIND":Vector2(x-212.*k,y-47.*k),"USE":Vector2(x-77.*k,y-108.*k)}
	at.WING=Vector2(x-236.*k,y-122.*k)
	at.LID=Vector2(x-237.*k,y-121.*k)
	if O.values.layout:
		for key in ["USE","BREAK","JUMP","VIEW","REWIND","LID"]: at[key].y-=10.*O.values.layout
	if mirror:
		stick_pos.x=safe.end.x-115.*u
		for key in at: at[key].x=safe.position.x+x-at[key].x
	# The pause-atlas entry and radar both open the map; the gear goes straight to settings.
	var row:=["PAUSE","BAG","LOG","PREFS"]
	for i in 4: at[row[i]]=Vector2(x-(29.+(3-i)*70.)*u,safe.position.y+30.*u)
	phone_rect=Rect2(Vector2(x-53.*u,safe.position.y+75.*u),Vector2.ONE*48.*u)
	at.SKY=Vector2(x-93.*u,safe.position.y+99.*u)
	at.CITY=Vector2(x-155.*u,safe.position.y+99.*u)
	at.ATLAS=safe.position+Vector2.ONE*(83.*u+5.)
	for key in at: controller.ACTIONS[key] = at[key]/screen
	if drive_active: _drive_aliases()
	controller.reset_touches()
	queue_redraw()

func button_scale()->float:
	return O.scale()

func hud_unit()->float:
	return clampf(minf(safe.size.y/660.,safe.size.x/1040.),.72,1.25)

func diameter(key: String) -> float:
	var u:=hud_unit()
	if key=="ATLAS": return 166.*u
	if key in ["PAUSE","BAG","LOG","PREFS"]: return 58.*u
	if key in ["SKY","CITY"]: return 48.*u
	return button_scale()*u*float({"USE":128.,"LOW":51.,"RUN":51.}.get(key,62.))

func available(key: String) -> bool:
	if scene.mission==null: return true
	if scene.districts.country.driving():
		if key=="USE": return absf(scene.districts.country.tour.car.velocity)<.35
		return key in ["VIEW","RUN","JUMP","PAUSE","ATLAS"]
	if key=="WING":
		return not chart.aboard and not controller.player.passenger and controller.player.is_physics_processing() and (chart.cover.is_empty() or controller.player.flight.enabled)
	if controller.player.flight.enabled: return key in Instruments.AIR or key in ["PAUSE","ATLAS","BAG","LOG","PREFS"]
	if key=="LOW": return not chart.aboard and not controller.player.passenger and controller.player.is_physics_processing()
	if key=="LID": return not chart.cover.is_empty() and not chart.aboard
	if key=="USE": return not chart.door.is_empty()
	if key=="BREAK": return chart.can_break
	if key=="REWIND": return chart.can_rewind
	if key=="CITY": return false # Pause sheet owns the exit command.
	if chart.aboard: return key in ["LOG","BAG","PAUSE","PREFS"]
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
		if session!=-2 and not walking and not scene.districts.country.driving() and not controller.player.flight.enabled: controller.reset_touches()
		session = chart.region
		preload("../interface/session.gd").remember(scene,session)
		last_ride = chart.aboard
	queue_redraw()

func _process(dt):
	if atlas: atlas.pad_tick(self,dt)
	if O.values.calm and controller.player and controller.player.viewmodel and sheet=="":
		controller.player.viewmodel.sway*=.2
		controller.player.viewmodel.landing*=.4
	if controller.finished or not visible or (desktop and not scene.districts): return
	if sheet!="": return
	tick-=dt
	if tick<=0:
		tick=.12
		sync()

# Map pins and saved address labels may contain raw X/Z. Preserve a named
# destination when supplied; otherwise identify only matching surveyed POIs,
# or the actual region (not an invented location).
static func marker_title(label:String,point:Vector2,deck:int,world_space:bool,region:int) -> String:
	var coords:=label.replace(" / "," ").replace("/"," ").split(" ",false)
	var numeric:=coords.size()==2 and coords[0].is_valid_float() and coords[1].is_valid_float()
	if world_space and not numeric and not label.strip_edges().is_empty(): return label
	var frame:=Town.family(region)
	if frame>=Geo.SHIFT.size(): return "Метка · Вне карты"
	var world_point:=point if world_space else point+Geo.xz(Geo.SHIFT[frame])
	if not Geo.WORLD.has_point(world_point): return "Метка · Вне карты"
	var family:=Geo.inside(world_point)
	if family<0: return "Метка · Межгород"
	var local:=world_point-Geo.xz(Geo.SHIFT[family])
	# The current neighbourhood already has its POIs; avoid generating the
	# distant city survey inside this HUD paint for a restored coordinate pin.
	if family==frame:
		for item in Town.poi(family):
			if item[1].distance_squared_to(local)<=1. and int(item[3])==deck:
				return item[0]
	return "Метка · "+Town.TITLES[family]

static func metric(m:float) -> String:
	return ("%d м"%roundi(m)) if m<1000. else ("%.1f км"%(m*.001)).replace(".",",")

var _marker_cache_key:Array = []
var _marker_cache_title:String = ""

func _cached_marker_title(label:String,point:Vector2,deck:int,world_space:bool,region:int) -> String:
	var key:Array = [label,point,deck,world_space,region]
	if key!=_marker_cache_key:
		_marker_cache_key = key
		_marker_cache_title = marker_title(label,point,deck,world_space,region)
	return _marker_cache_title

func goal_readout() -> Dictionary:
	var label:String=chart.goal_name
	var marker:bool=chart.pin.is_finite() or chart.overland.destination.is_finite()
	var metres:float=chart.eye.distance_to(chart.target) if chart.target.is_finite() else INF
	if chart.overland.destination.is_finite():
		var point:Vector2=chart.overland.destination
		label=_cached_marker_title(chart.overland.title,point,0,true,chart.region)
		metres=Geo.xz(scene.districts.country.current()).distance_to(point)
	elif chart.pin.is_finite():
		label=_cached_marker_title("",chart.pin,chart.gps.floor_y,false,chart.region)
		metres=chart.eye.distance_to(chart.pin)
	var distance:=""
	if not chart.route.is_empty(): distance=metric(chart.gps.metres)
	elif is_finite(metres): distance="≈ "+metric(metres)
	# A road closure is not replaced by a fictitious route distance.
	if not chart.gps.why.is_empty() and not controller.player.flight.enabled and chart.route.is_empty() and marker:
		# Retain the closure as context; approximate distance is explicitly direct.
		if distance.is_empty(): distance=chart.gps.why
		else: label+=" · "+chart.gps.why
	return {"label":label,"distance":distance,"marker":marker}

func _draw():
	if not is_instance_valid(controller) or controller.finished or scene.mission==null: return
	regions.clear()
	if hub.visible: return
	if sheet!="":
		self_modulate.a = 1.
		_draw_sheet()
		return
	self_modulate.a = O.alpha()
	var wheel=scene.districts.country.tour if scene.districts.country.driving() else null
	_sync_drive(wheel!=null)
	if wheel and not desktop:
		case_box=Rect2()
		_draw_drive(wheel)
		return
	Glass.field_disc(self,phone_rect.get_center(),phone_rect.size.x,"phone","",not phone_taps.is_empty())
	case_box = Rect2()
	var stream=controller.player.interior_world
	var suppress:bool=stream!=null and stream.prompts_suppressed()
	var interior_owns_hint:bool=stream!=null and stream.inside and stream.hint!=null and stream.hint.is_visible_in_tree()
	var interior_action:bool=stream!=null and stream.inside and (interior_owns_hint or not chart.door.is_empty())
	if not suppress and not interior_action and not book.tip.is_empty():
		case_box = Rect2(safe.end-Vector2(293,319)*hud_unit(),Vector2(286,51)*hud_unit())
		if mirror: case_box.position.x=safe.position.x+4
		Glass.field_card(self,case_box,6,true)
		Glass.icon(self,"talk" if book.action=="DIALOG" else "paper",Vector2(case_box.position.x+23,case_box.get_center().y),26)
		Glass.text(self,case_box.position+Vector2(40,15),("Y   " if desktop else "")+book.tip.get_slice(" · ",0),case_box.size.x-43,16)
		Glass.text(self,case_box.position+Vector2(40,35),book.subtitle(),case_box.size.x-43,13,Glass.GOLD)
	if wheel:
		Glass.gauge(self,safe.position+Vector2(safe.size.x*.5,safe.size.y-86),wheel.car.velocity,wheel.car.velocity<0.)
	var air=controller.player.flight
	if air.enabled: Instruments.draw(self,air,Vector2(safe.get_center().x,safe.position.y+153.*hud_unit()),hud_unit())
	if desktop:
		if wheel: Glass.text(self,safe.position+Vector2(16,45),"GT  ·  WASD   Shift   Space   X   E",420,19)
		if chart.pin.is_finite() or chart.overland.destination.is_finite():
			var box:=Rect2(safe.end.x-356,safe.position.y,346,66)
			Glass.panel(self,box)
			Glass.text(self,box.position+Vector2(19,33),chart.gps.why if chart.route.is_empty() else "GPS    %d м     "%roundi(chart.gps.metres)+chart.gps.cue,310,19,O.accent())
		return
	var p := safe.position
	var u:=hud_unit()
	var rr:=83.*u
	var cp:=p+Vector2.ONE*(rr+5.)
	chart.draw(self,cp,rr,chart.eye,chart.span)
	var goal:=goal_readout()
	var distance:String=goal.distance
	var label := chart.chapter
	var subtitle:String=goal.label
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
		var stats:=Vector2(p.x+4.,cp.y+rr+10.*u)
		var cardw:=clampf(safe.size.x*.305,270.,372.)
		Glass.field_card(self,Rect2(stats,Vector2(cardw,49)),5,true)
		Glass.text(self,stats+Vector2(12,16),title,cardw-24,19,Glass.PEARL)
		var bar:=Rect2(stats+Vector2(12,31),Vector2(cardw-24,6))
		draw_rect(bar,Color("465159"))
		bar.size.x*=clampf(progress,0.,1.)
		draw_rect(bar,Glass.GOLD)
		Readout.field_goal(self,stats+Vector2(0,54),cardw,"Метка" if goal.marker else "Сюжет",subtitle,distance.strip_edges().trim_prefix("·").strip_edges() if distance!="" else "")
		Glass.field_stick(self,stick_pos,controller.stick_radius(size),controller.stick,controller.player.touch_sprint)
	for key in controller.ACTIONS:
		if key=="ATLAS": continue
		var enabled:=available(key)
		if not enabled:
			# Stable silhouettes show context without activating an unavailable action.
			if not air.enabled and not wheel and not chart.aboard and key in ["USE","BREAK","REWIND"]:
				Glass.field_disc(self,size*controller.ACTIONS[key],diameter(key),str(ICON.get(key,"use")),str({"USE":"Действие","BREAK":"Удар","REWIND":"Откат"}[key]),false,key=="USE",true)
			continue
		var pos: Vector2 = size*controller.ACTIONS[key]
		var icon:String=str(ICON.get(key,"settings"))
		var touched:bool=controller.touches.values().has(key)
		if key in ["PAUSE","BAG","LOG","PREFS"]:
			Glass.field_disc(self,pos,diameter(key),"map" if key=="PAUSE" else icon,"",touched)
			if key=="LOG" and book.unread: draw_circle(pos+Vector2(17,-18)*u,3.8*u,Glass.GOLD,true,-1,true)
			continue
		if key=="WING":
			Glass.field_disc(self,pos,diameter(key),"wing","Сложить" if air.enabled else "Крылья",touched)
			continue
		if air.enabled and key in Instruments.AIR:
			var item:Array=Instruments.AIR[key]
			Glass.field_disc(self,pos,diameter(key),item[1],item[2],controller.touches.values().has(item[0]),key=="USE")
			continue
		if key=="SKY":
			Glass.field_disc(self,pos,diameter(key),"rail" if scene.districts.active else "sky","",touched)
			continue
		if wheel and key=="USE": icon="out"
		if wheel and key in ["JUMP","RUN"]:
			Glass.disc(self,pos,diameter(key)*.94,"glass",controller.touches.values().has(key),false)
			Glass.text(self,pos-Vector2(48,0),"Тормоз" if key=="JUMP" else "Турбо",96,17,Glass.PEARL,true)
			continue
		var caption:String=str({"LOW":"Встать" if controller.player.crouched else "Присесть","RUN":"Бег","VIEW":"Камера","JUMP":"Прыжок","BREAK":"Удар","REWIND":"Откат","USE":"Действие","LID":"Щиток"}.get(key,""))
		if key=="LOW": icon="low"
		if key=="LID": caption=chart.cover.get_slice(" ",0)
		if key=="USE":
			if "Поговорить" in chart.door: icon="talk"
			caption="" if interior_owns_hint else chart.door.get_slice(" · ",0)
		Glass.field_disc(self,pos,diameter(key),icon,caption,touched or key=="LOW" and controller.player.crouched,key=="USE")

# Driving controls use the same actual TouchControls finger ownership,
# player.touch_move axes, JUMP brake and RUN boost sampled by touring.gd.
# No physics, save or camera geometry is owned here.
func _drive_aliases():
	var boxes:Dictionary=drive_layout.boxes
	var screen:=get_viewport_rect().size
	var aliases:={"VIEW":"VIEW","PAUSE":"PAUSE","ATLAS":"MAP","USE":"EXIT","JUMP":"BRAKE","RUN":"BOOST"}
	for key in aliases:
		drive_previous_actions[key]=controller.ACTIONS[key]
		controller.ACTIONS[key]=boxes[aliases[key]].get_center()/screen

func _sync_drive(active:bool):
	if active==drive_active: return
	drive_active=active
	if active: _drive_aliases()
	else:
		for key in drive_previous_actions: controller.ACTIONS[key]=drive_previous_actions[key]
		drive_previous_actions.clear()
	drive_reverse=false
	drive_exit_blocked=0
	phone_taps.clear()

func _draw_drive(wheel):
	var held:={}
	for key in drive_layout.boxes:
		held[key]=controller.touches.values().has(_drive_role(key))
	var owner=DrivingHUD.audio(scene)
	var stopped:bool=absf(wheel.car.velocity)<=.35
	var blocked:bool=drive_exit_blocked>Time.get_ticks_msec() and stopped and not held.GAS
	DrivingHUD.draw(self,drive_layout,chart,wheel.car,{
		"held":held,"steer":controller.player.touch_move.x,"reverse":drive_reverse,
		"station":owner.station if owner else -1,
		"disabled":{"RADIO":not owner,"EXIT":not stopped or held.GAS,"DIR":not stopped or held.GAS},
		"show_exit_hint":blocked,
		"exit_hint":"Выход заблокирован" if blocked else ("Отпустите газ" if stopped and held.GAS else "Остановитесь для выхода")
	})

func _drive_role(key:String)->String:
	match key:
		"BRAKE": return "JUMP"
		"BOOST": return "RUN"
		_: return "DRIVE_"+key

func _drive_axes():
	var held:Array=controller.touches.values()
	var steer:float=controller.stick.x if held.has("DRIVE_STEER") else float(int(held.has("DRIVE_RIGHT"))-int(held.has("DRIVE_LEFT")))
	controller.player.touch_move=Vector2(steer,(1. if drive_reverse else -1.) if held.has("DRIVE_GAS") else 0.)
	controller.player.touch_sprint=held.has("RUN")

func _drive_touch(event)->bool:
	var id:int=event.index
	var boxes:Dictionary=drive_layout.boxes
	var touches:Dictionary=controller.touches
	var wheel=scene.districts.country.tour
	if event is InputEventScreenTouch:
		var pos:Vector2=event.position
		if not event.pressed or event.canceled:
			var role:String=touches.get(id,"")
			var tap:bool=controller.menu_presses.has(id) and not event.canceled and pos.distance_to(controller.menu_presses[id])<=20.
			controller.menu_presses.erase(id)
			touches.erase(id)
			if role=="DRIVE_STEER": controller.stick=Vector2.ZERO
			if role=="look" and controller.look_index==id: controller.look_index=-1
			_drive_axes()
			if tap and role.begins_with("DRIVE_"):
				var key:String=role.trim_prefix("DRIVE_")
				if boxes.has(key) and boxes[key].has_point(pos):
					match key:
						"VIEW": controller.player.toggle_view()
						"RADIO": DrivingHUD.cycle_radio(scene)
						"EXIT":
							if absf(wheel.car.velocity)<=.35 and not touches.values().has("DRIVE_GAS"):
								if not controller.player.interact_aimed(): drive_exit_blocked=Time.get_ticks_msec()+1400
								else: _sync_drive(false)
						"DIR":
							if absf(wheel.car.velocity)<=.35 and not touches.values().has("DRIVE_GAS"): drive_reverse=not drive_reverse
						"MAP": open("ATLAS")
						"PAUSE": open("PAUSE")
						"PHONE": hub.open("phone")
			queue_redraw()
			return true
		if touches.has(id): return true
		var key:=DrivingHUD.hit(boxes,pos)
		# Secondary menus and camera/radio/exit are taps, not accidental
		# actions when the driver drags through them to look around.
		if not key.is_empty():
			var role:=_drive_role(key)
			if key=="STEER" and touches.values().has(role): role="guard"
			touches[id]=role
			O.feedback()
			if key in ["VIEW","RADIO","EXIT","DIR","MAP","PAUSE","PHONE"]: controller.menu_presses[id]=pos
			if role=="DRIVE_STEER": controller.stick=Vector2(DrivingHUD.slider(boxes.STEER,pos),0)
			_drive_axes()
		elif controller.look_index==-1:
			controller.look_index=id
			touches[id]="look"
		queue_redraw()
		return true
	if event is InputEventScreenDrag and touches.has(id):
		if controller.menu_presses.has(id) and event.position.distance_to(controller.menu_presses[id])>20.: controller.menu_presses.erase(id)
		var role:String=touches[id]
		if role=="DRIVE_STEER":
			controller.stick=Vector2(DrivingHUD.slider(boxes.STEER,event.position),0)
			_drive_axes()
		elif role=="look":
			controller.player.apply_look(event.relative*O.axis()*1.35)
		queue_redraw()
	return true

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
	queue_redraw()

func _input(event):
	if hub.visible: return
	if desktop and sheet=="" and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not controller.finished and scene.transit and not scene.transit.opened:
		controller.player.apply_look(event.relative*O.axis())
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
		var riding:bool=scene.mission!=null and scene.districts.country.driving()
		_sync_drive(riding)
		if riding and not desktop and (event is InputEventScreenTouch or event is InputEventScreenDrag):
			return _drive_touch(event)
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
			controller.player.apply_look(event.relative*O.axis()*1.35)
			if O.values.calm: controller.player.viewmodel.sway*=.15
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
