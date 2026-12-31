extends Node2D
const Readout=preload("interface/hud/readout.gd")

# Coordinates are in stretched canvas units. No simulated mouse events.
const Glass = preload("mobile/skin.gd")
const ICON = {KEY_M:"map",KEY_I:"bag",KEY_J:"book",KEY_ESCAPE:"settings",KEY_V:"wing",KEY_F:"fire",KEY_Q:"dash",KEY_R:"thread",KEY_C:"look",KEY_Z:"down",KEY_G:"wall",KEY_LEFT:"left",KEY_RIGHT:"right",KEY_SPACE:"jump",KEY_H:"horn"}
const O=preload("interface/options.gd")
const LOCK:=-15
const STORY:=-17
const ENDING:=-18
var gestures:={}
const PARK:=-11
const STEER:=-12
const HUB:=-13
const REAR:=-14
var parking:=false
var steering:=0.
const GAS := -7
const GEAR := -8
var driving := false
var drive = preload("mobile/drive.gd").new()
var radar = preload("mobile/radar.gd").new()
var game
var ui
var pad = Vector2.ZERO
var center = Vector2.ZERO
var hands = {}
var sprint_latched:=false
var taps:={}
var atlas_presses := {}
var buttons = []
var size = Vector2.ZERO
var inset = 0.
var inset_right := 36.0
var inset_top := 24.0
var inset_bottom := 40.0
var styles := {}
var cyan = Color("eadcc3")
var amber = Color("d8b46c")
var ink = Color("071627d9")
var last_state = []
var box_origin = Vector2.ZERO
var stick_on_right:=false

func _ready():
	ui = get_parent()
	game = ui.get_parent()
	O.load_once()
	stick_on_right=bool(O.values.left)
	ui.info.get_parent().hide()
	ui.status_frame.hide()
	get_viewport().size_changed.connect(layout)
	layout()


func layout():
	size = get_viewport_rect().size
	var safe := Glass.bounds(size)
	inset = safe.position.x
	inset_right = size.x-safe.end.x
	inset_top = safe.position.y
	inset_bottom = size.y-safe.end.y
	center = Vector2(size.x-inset_right-125 if stick_on_right else inset+125,size.y-inset_bottom-123)
	box_origin = (size - Vector2(852, 580)) * .5
	ui.panel.position = box_origin
	ui.aim.position = size * .5 - Vector2(10, 18)
	ui.info.get_parent().position = Vector2(inset, inset_top)
	ui.bar.get_parent().position = Vector2(inset, inset_top + 56)
	reset()
	refresh()


func reset():
	sprint_latched=false
	taps.clear()
	if driving and is_instance_valid(game.car): game.car.lever = false
	pad = Vector2.ZERO
	parking=false
	steering=0.
	drive.cancel()
	hands.clear()
	gestures.clear()
	atlas_presses.clear()
	queue_redraw()


func held(key):
	if key==KEY_SPACE and driving and parking: return true
	if key==-2 and driving: return hands.values().has(KEY_LEFT) or hands.values().has(KEY_RIGHT) or hands.values().has(STEER)
	return hands.values().has(key)


func add(key, text, x, y, w, h, tint = Color.WHITE):
	buttons.append([Rect2(x, y, w, h), key, text, tint])


func car_action() -> String:
	if not game.has_method("car_near") or not is_instance_valid(game.car):
		return ""
	if game.car.swinging: return ""
	if game.car.occupied:
		if absf(game.car.velocity)>.12: return ""
		if game.car.corridor(-1,game.hero.position,false).is_empty() and game.car.corridor(1,game.hero.position,false).is_empty(): return ""
		return "Выйти"
	var cargo: String = game.car.cargo_action(game.hero.position)
	if cargo!="": return cargo if game.car_near() else ""
	if game.car.coach.extended(): return ""
	if game.car.selector(game.hero.position): return "Сменить авто"
	return "В машину" if game.car_near() else ""


func opacity()->float:
	return O.alpha()

func button_scale()->float:
	return O.scale()

func refresh():
	var right = size.x - inset_right
	var bottom = size.y - inset_bottom
	buttons.clear()
	if ui.menu == "":
		var next: bool = is_instance_valid(game.car) and game.car.occupied
		if next!=driving:
			driving = next
			drive.reverse = false
			reset()
			radar.source = Vector2.INF
		var sc: float = button_scale()
		var d := maxf(86.,98.*sc)
		var y: float = inset_top
		var l: float = inset
		modulate.a = opacity()
		radar.avenue(game)
		if driving:
			add(KEY_M,"Атлас",l+218,y,86,86)
			add(KEY_ESCAPE,"Пауза",l+312,y,86,86)
			add(REAR,"",l+406,y,86,86)
			add(KEY_L,"Дальний" if game.car.high_beam else "Ближний",l+500,y,123,86)
			add(KEY_N,"Телефон",l+502,y+96,86,86)
			if not car_action().is_empty(): add(KEY_E,"Выйти",right-204,y,204,86)
		else:
			# Open the map directly on the minimap. Settings remain in pause and PhoneOS.
			for i in 4:
				add([KEY_I,KEY_J,KEY_N,KEY_ESCAPE][i],["Вещи","Журнал","Телефон","Пауза"][i],right-(4-i)*91,y,86,86)
		add(KEY_M,"",l+3,y+3,200,200)
		var first := buttons.size()
		if driving:
			center = Vector2(l+134,bottom-78)
			if O.values.analog:
				add(STEER,"",l,bottom-142,259,142)
			else:
				add(KEY_LEFT,"",l,bottom-142,121,142)
				add(KEY_RIGHT,"",l+138,bottom-142,121,142)
			add(PARK,"P",l+147,bottom-256,d,d)
			add(KEY_H,"",l+12,bottom-256,d,d)
			add(KEY_X,"Ручник",l+264,bottom-256,114,d)
			add(GAS,"",right-d,bottom-d*1.73,d,d*1.73)
			add(KEY_SPACE,"Тормоз",right-d*2.56,bottom-d,d*1.43,d)
			add(KEY_C,"",right-d*2.36,bottom-d*2.16,d,d)
			if absf(game.car.velocity)<=.12: add(GEAR,"D" if drive.reverse else "R",l+272,bottom-d,d,d)
		else:
			center = Vector2(l+125,bottom-123)
			add(KEY_SPACE,"",right-1.43*d,bottom-1.43*d,1.41*d,1.41*d)
			add(KEY_R,"",right-1.07*d,bottom-2.57*d,d,d)
			add(KEY_Q,"",right-2.58*d,bottom-1.20*d,d,d)
			add(KEY_V,"",right-3.73*d,bottom-1.12*d,d,d)
			if not game.flying:
				if game.stage not in [1,6]:
					add(KEY_Y,"Сменить",right-3.65*d,bottom-2.57*d,d,d)
				if game.stage in [1,6] or game.stage==0 and game.weapon==1:
					add(ENDING if game.stage==6 else STORY,["Башня","Откат","Выбор"][mini(2,game.stage)],right-2.39*d,bottom-2.57*d,d,d)
				else:
					var title:String="Стопор" if game.stage==3 and game.weapon==1 else game.names[game.weapon-1]
					add(KEY_F,title,right-2.39*d,bottom-2.57*d,d,d)
				if game.kit.can_lock(game) and (is_instance_valid(game.focus.candidate) or is_instance_valid(game.focus.locked)):
					add(LOCK,"",right-1.30*d,bottom-3.74*d,d,d)
			if game.flying: add(KEY_Z,"",l+264,bottom-d,d,d)
			elif game.wall_near(): add(KEY_G,"",right-4.91*d,bottom-2.35*d,d,d)
			if not car_action().is_empty():
				add(KEY_E,car_action(),right-6.25*d,bottom-1.10*d,2.42*d,d)
		if O.values.layout:
			for i in range(first,buttons.size()):
				var rect:Rect2=buttons[i][0]
				if rect.get_center().x>size.x*.5:
					rect.position.y-=11.*O.values.layout
					buttons[i][0]=rect
		if stick_on_right:
			center.x = right-(center.x-l)
			for i in range(first,buttons.size()):
				var rect: Rect2 = buttons[i][0]
				rect.position.x = l+right-rect.end.x
				buttons[i][0] = rect
			if driving and not O.values.analog:
				buttons[first][1]=KEY_RIGHT
				buttons[first+1][1]=KEY_LEFT
	else:
		modulate.a = 1.
		var a = box_origin
		add(KEY_ESCAPE, "×", a.x + 752, a.y + 4, 86, 86, amber)
		if ui.menu == "map":
			ui.body.text = "БЫСТРЫЙ ПЕРЕХОД    /    Час прилива"
			for i in 6:
				add(
					KEY_1 + i,
					game.locations[i] if i < 5 else "Врата   %d / 6" % game.seals.size(),
					a.x + 30,
					a.y + 53 + 87 * i,
					394,
					86,
					cyan if i == 5 else Color.WHITE
				)
			add(KEY_7, "Баня Pacific", a.x + 476, a.y + 480, 162, 86, cyan)
			add(KEY_8, "Морозов", a.x + 646, a.y + 480, 166, 86, amber)
	queue_redraw()

func task():
	return Readout.objective(game)

func update_state():
	var state = [not driving or absf(game.car.velocity)<=.12,ui.menu, game.weapon, game.flying, game.stage, is_instance_valid(game.car) and game.car.occupied, car_action(), game.wall_near(), game.wallwalk.active,is_instance_valid(game.focus.candidate) or is_instance_valid(game.focus.locked)]
	if state != last_state:
		if not last_state.is_empty() and last_state[1] != ui.menu:
			reset()
		last_state = state
		refresh()
	elif ui.menu=="":
		radar.avenue(game)
		queue_redraw()

func pedals():
	if not driving: return
	pad.x = steering if held(STEER) else float(int(held(KEY_RIGHT))-int(held(KEY_LEFT)))
	game.car.lever = held(KEY_X)
	pad.y = (1. if drive.reverse else -1.) if held(GAS) else 0.


func handle(e):
	if e is InputEventScreenDrag and taps.has(e.index):
		if e.position.distance_to(taps[e.index][0])>18.: taps[e.index][1]=false
		return
	if e is InputEventScreenTouch:
		if not e.pressed or e.canceled:
			if taps.has(e.index):
				var tap:Array=taps[e.index]
				var key:int=hands.get(e.index,0)
				taps.erase(e.index)
				hands.erase(e.index)
				if not e.canceled and tap[1] and e.position.distance_to(tap[0])<=18. and ui.menu=="":
					if key in [STORY,ENDING]:
						if not game.flying and not game.car.occupied and game.stage==tap[2]:
							if key==ENDING: ui.hub.open("outcome")
							else: ui.story_action(game.stage)
						update_state()
						return
					ui.toggle({KEY_N:"phone",KEY_I:"bag",KEY_J:"log",KEY_F2:"settings"}[key])
				return
			if gestures.has(e.index):
				var start_data:Array=gestures[e.index]
				gestures.erase(e.index)
				if not e.canceled and ui.menu=="":
					var travel:Vector2=e.position-start_data[0]
					if hands.get(e.index)==KEY_Y and not game.flying and not game.car.occupied and game.stage not in [1,6] and absf(travel.y)<42.:
						if travel.x < -42.:
							var prev:int=game.weapon-1
							if prev==0:prev=5 if game.kit.available() or game.kit.at_locker(game) else 4
							game.command(KEY_0+prev)
						else:game.command(KEY_Y)
					elif hands.get(e.index)==LOCK:
						if Time.get_ticks_msec()-start_data[1]>430: game.focus.clear()
						elif travel.length()<30.: game.focus.cycle(game)
				update_state()
			if hands.get(e.index, 0) == -2:
				sprint_latched=false
				pad = Vector2.ZERO
			hands.erase(e.index)
			pedals()
			if atlas_presses.has(e.index):
				var start: Vector2 = atlas_presses[e.index]
				atlas_presses.erase(e.index)
				if not e.canceled and ui.menu == "" and start.distance_to(e.position) <= 20.:
					game.command(KEY_M)
					update_state()
			queue_redraw()
			return
		if hands.has(e.index):
			return  # duplicate press for an already captured finger
		for b in buttons:
			if not b[0].has_point(e.position):
				continue
			var action = b[1]
			O.feedback()
			hands[e.index] = action
			if action in [KEY_N,KEY_I,KEY_J,KEY_F2,STORY,ENDING]:
				taps[e.index]=[e.position,true,game.stage]
			elif action == KEY_M:
				atlas_presses[e.index] = e.position
			elif action==REAR: pass # Sampled as a held input by the driving camera.
			elif action==HUB:
				ui.hub.open("pause")
				return
			elif driving and action==PARK:
				parking=not parking
				pedals()
			elif driving and action==STEER:
				steering=clampf((e.position.x-center.x)/102.,-1.,1.)
				pedals()
			elif driving and action in [KEY_LEFT,KEY_RIGHT,GAS,KEY_SPACE,KEY_X]:
				if action==GAS: parking=false
				pedals()
			elif driving and action==KEY_L:
				game.car.focus_lamps(not game.car.high_beam)
				refresh()
			elif driving and action==KEY_H: drive.signal_car(game.car)
			elif driving and action==GEAR:
				if absf(game.car.velocity)<=.12 and not held(GAS):
					drive.reverse = not drive.reverse
					refresh()
			elif action in [LOCK,KEY_Y]:
				gestures[e.index]=[e.position,Time.get_ticks_msec()]
			elif action in [KEY_P, KEY_T, KEY_K, KEY_B]:
				ui.toggle("")
				game.command(action)
			elif action==KEY_F:
				game.command(KEY_F)
			elif action != KEY_R and action != KEY_Z:
				game.command(action)
			update_state()
			queue_redraw()
			return
		if ui.menu != "":
			return
		if not driving and e.position.distance_to(center) < 124 and not held(-2):
			hands[e.index] = -2
			stick(e.position)
		elif not held(-3) and (driving or e.position.distance_to(center) >= 124):
			hands[e.index] = -3
	elif e is InputEventScreenDrag:
		if atlas_presses.has(e.index) and e.position.distance_to(atlas_presses[e.index]) > 20.:
			atlas_presses.erase(e.index)
			if not held(-3):
				hands[e.index] = -3
		var mode = hands.get(e.index, 0)
		if mode==STEER:
			steering=clampf((e.position.x-center.x)/102.,-1.,1.)
			pedals()
			queue_redraw()
		if mode == -2:
			stick(e.position)
		if (mode==-3 or mode==KEY_F or (mode==KEY_SPACE and game.flying)) and ui.menu=="":
			var delta: Vector2 = -e.relative * O.axis() * .0043
			if mode==KEY_F: delta*=float(O.values.aim_sense)/maxf(1.,O.values.camera_sense)
			if driving: drive.drag(delta)
			elif not game.flying and game.anchor != null and Vector2(game.vel.x, game.vel.z).length_squared() > 9.0:
				game.chase.nudge(delta)
			else:
				game.yaw += delta.x
				game.pitch = clampf(game.pitch + delta.y, -1.27, 1.39)


func stick(point):
	pad = ((point - center) / 93.).limit_length()
	var magnitude: float = pad.length()
	sprint_latched=O.run_latch(magnitude,sprint_latched)
	pad = Vector2.ZERO if magnitude <= .11 else pad * ((magnitude - .11) / (.89 * magnitude))
	queue_redraw()


func menu_button(rect: Rect2, b: Array, active: bool) -> void:
	var key := str(b[1]) + ("+" if active else "-")
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = Color("657570a8") if active else Color("182226ba")
		style.border_color = Color("c6cfc34b")
		style.set_border_width_all(1)
		style.set_corner_radius_all(13)
		styles[key]=style
	draw_style_box(styles[key],rect.grow(-2))
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,rect.size.y*.5+7),
		Glass.Words.ui(b[2]),HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,20,b[3])


func _draw():
	if ui.menu=="hub": return
	if ui.menu!="":
		for b in buttons: menu_button(b[0],b,held(b[1]))
		return
	var top := Vector2(inset,inset_top)
	radar.draw(self,top+Vector2(103,103),100.,radar.eye,radar.span)
	if driving:
		if radar.pin.is_finite():
			var distance:=preload("interface/atlas.gd").metres(radar.route)
			var label:=O.tr2("Нет доступного пути","No accessible route") if radar.route.is_empty() else "GPS   ·   %d м"%roundi(distance)
			Glass.panel(self,Rect2(top+Vector2(218,100),Vector2(278,66)))
			Glass.text(self,top+Vector2(230,133),label,255,18,O.accent(),true)
		var right: float = size.x-inset_right
		var g := Vector2(right-76,inset_top+166)
		Glass.gauge(self,g,game.car.velocity,drive.reverse)
		if car_action().is_empty():
			Glass.panel(self,Rect2(right-252,inset_top,252,72))
			Glass.text(self,Vector2(right-252,inset_top+36),"Дверь открыта" if game.car.swinging else ("Остановись для выхода" if absf(game.car.velocity)>.12 else "Нет места для выхода"),252,18,Glass.PEARL,true)
	else:
		Glass.stick(self,center,106.*button_scale(),pad)
		Readout.courier(self,top+Vector2(214,4),game,radar)
		if game.flying: draw_flight(top)
		if not game.flying and game.stage==3: game.focus.draw(self,game)
	for b in buttons:
		var rect: Rect2 = b[0]
		var key: int = b[1]
		var p := rect.get_center()
		if key==KEY_M and rect.size.x==200.: continue
		var down: bool = held(key)
		if key in [KEY_N,KEY_I,KEY_J,KEY_F2,KEY_ESCAPE,KEY_M]:
			Glass.tile(self,p,"phone" if key==KEY_N else ("settings" if key==KEY_F2 else ICON[key]),b[2],down)
			continue
		if key==LOCK:
			Glass.disc(self,p,rect.size.x*.94,"",down or is_instance_valid(game.focus.locked))
			for i in 4:
				draw_arc(p,rect.size.x*.186,i*PI*.5+.19,(i+1)*PI*.5-.19,10,Glass.PEARL,2.8,true)
			draw_circle(p,4.,Glass.GOLD)
		elif key in [STORY,ENDING,KEY_F]:
			Glass.disc(self,p,rect.size.x*.95,"",down,true)
			Glass.text(self,p-Vector2(44,0),b[2],88,17,Glass.GOLD,true)
		elif game.flying and not driving and key in [KEY_SPACE,KEY_Z,KEY_V]:
			var label:String={KEY_SPACE:"Пикировать",KEY_Z:"Посадка",KEY_V:"Сложить"}[key]
			Glass.disc(self,p,rect.size.x*.94,"",down,key==KEY_SPACE)
			Glass.icon(self,"down" if key!=KEY_V else "wing",p-Vector2(0,11),rect.size.x*.37,Glass.GOLD)
			Glass.text(self,p+Vector2(-rect.size.x*.5,17),label,rect.size.x,15,Glass.PEARL,true)
		elif key==REAR:
			Glass.disc(self,p,81,"",down)
			draw_texture_rect(preload("interface/symbols.gd").get_icon("REAR"),Rect2(p-Vector2(24,24),Vector2(48,48)),false,O.accent() if down else Glass.PEARL)
		elif key==STEER:
			Glass.panel(self,rect.grow(-4))
			draw_line(p-Vector2(103,0),p+Vector2(103,0),Glass.PEARL,3.)
			draw_circle(p+Vector2(103*pad.x,0),32,O.accent())
		elif key==PARK:
			Glass.panel(self,rect.grow(-4),parking,42)
			Glass.text(self,p-Vector2(38,0),"(P)",76,27,Glass.GOLD if parking else Glass.PEARL,true)
		elif driving and key in [KEY_SPACE,GAS]:
			Glass.pedal(self,rect,key==GAS,down)
		elif key in [KEY_Y,-1,KEY_E,GEAR,KEY_X,KEY_L]:
			Glass.panel(self,rect.grow(-4),key==KEY_E or down,19)
			if key==KEY_E: Glass.icon(self,"out" if driving else "car",p-Vector2(rect.size.x*.36,0),38)
			Glass.text(self,rect.position+Vector2(35 if key==KEY_E else 0,rect.size.y*.5),b[2],rect.size.x-(38 if key==KEY_E else 0),20,Glass.PEARL,true)
		else: Glass.disc(self,p,minf(rect.size.y,rect.size.x)*.94,ICON[key],down,key==KEY_SPACE)

func draw_flight(top:Vector2):
	var pitch:float=rad_to_deg(game.pitch)
	var mid:=Vector2(size.x*.5,top.y+61.)
	if mid.x<top.x+725.: mid.y=top.y+213.
	Glass.panel(self,Rect2(mid-Vector2(163,33),Vector2(326,66)),false,28)
	for k in range(-4,5):
		var x:=k*14.
		draw_line(mid+Vector2(x,-15),mid+Vector2(x,-6. if k%2 else -2.),Glass.PEARL,1.5)
	var marker:=mid+Vector2(clampf(pitch/75.,-1.,1.)*56.,-14.)
	draw_line(marker,marker+Vector2(0,14),Glass.GOLD,3.)
	Glass.text(self,mid-Vector2(45,-14),"%+d°"%roundi(pitch),90,17,Glass.GOLD,true)
	var altitude:float=game.hero.position.y-game.city.rim.ground(game.hero.position)
	Glass.text(self,mid-Vector2(161,0),"%d м"%roundi(maxf(altitude,0.)),92,18,Glass.PEARL,true)
	Glass.text(self,mid+Vector2(66,0),"%d км/ч"%roundi(game.vel.length()*3.6),96,17,Glass.PEARL,true)
	draw_arc(center,107.*button_scale(),PI*1.19,PI*(1.19+.62*maxf(.01,pad.length())),30,Glass.GOLD,4.,true)

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		reset()


func simulate(id, position, down):
	var e = InputEventScreenTouch.new()
	e.index = id
	e.position = position
	e.pressed = down
	handle(e)


# Scripted driver, not handle(). Translate the existing smoke action to
# real buttons. The final choice and confirmation are separate button events.
func press(key):
	update_state()
	if key==KEY_F and (game.stage in [1,6] or game.stage==0 and game.weapon==1):
		update_state()
		if game.stage!=6:
			press(STORY)
			return
		var choice:="end"+str(game.weapon-3)
		press(ENDING)
		for id in [choice,"end_yes"]:
			if not ui.hub.visible or not ui.hub.buttons.has(id): return
			ui.hub.buttons[id].pressed.emit()
		return
	if ui.hub.visible and key==KEY_ESCAPE:
		var close:=InputEventKey.new()
		close.pressed=true
		close.keycode=KEY_ESCAPE
		ui.hub._input(close)
		return
	for b in buttons:
		if b[1] == key:
			var p = b[0].get_center()
			simulate(4, p, true)
			simulate(4, p, false)
			return


func verify(failures):
	simulate(1, center - Vector2(0, 89), true)
	simulate(2, size * .5, true)
	var e = InputEventScreenDrag.new()
	e.index = 2
	e.relative = Vector2(20, -12)
	handle(e)
	press(KEY_V)
	if not game.flying or pad.y > -.8 or game.yaw >= 0:
		failures.append("multitouch")
	# Joystick + look + web + ascent: a lifted/cancelled finger must not
	# clear the remaining fingers. A second free-look pointer is ignored.
	for b in buttons:
		if b[1] == KEY_R:
			simulate(7,b[0].get_center(),true)
		if b[1] == KEY_SPACE:
			simulate(8,b[0].get_center(),true)
	simulate(9,size*.5+Vector2(28,0),true)
	if not (held(KEY_R) and held(KEY_SPACE) and held(-2) and held(-3)) or hands.has(9):
		failures.append("four independent touches")
	simulate(7,Vector2.ZERO,false)
	if held(KEY_R) or not held(KEY_SPACE) or pad.y > -.8:
		failures.append("individual web release")
	var cancel := InputEventScreenTouch.new()
	cancel.index = 1
	cancel.canceled = true
	handle(cancel)
	if not held(-3) or not held(KEY_SPACE) or not pad.is_zero_approx():
		failures.append("isolated touch cancellation")
	simulate(8,Vector2.ZERO,false)
	if buttons.any(func(b):return b[1] in [STORY,ENDING,KEY_F]):
		failures.append("ground action leaked into flight")
	press(KEY_V)
	var prior:int=game.weapon
	game.command(KEY_4)
	if game.weapon!=4: failures.append("story rewind selector")
	game.command(KEY_0+prior)
	press(KEY_M)
	if ui.menu != "map" or not hands.is_empty():
		failures.append("map")
	press(KEY_2)
	if ui.menu != "" or game.hero.position != game.points[1]:
		failures.append("destination")
	press(KEY_J)
	press(KEY_ESCAPE)
	if ui.menu != "":
		failures.append("close")
	press(KEY_ESCAPE)
	if not ui.hub.visible: failures.append("pause")
	ui.hub.go("settings")
	var bench=ui.hub.surface
	bench.choose("controls")
	bench.choose("left")
	bench.slide("camera_sense",87.)
	if not bench.draft.left or bench.draft.camera_sense!=87: failures.append("mirrored stick and sensitivity preview")
	bench.choose("undo")
	ui.hub.close()
	game.travel(0)
