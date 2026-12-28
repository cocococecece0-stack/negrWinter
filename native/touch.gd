extends Node2D

# Coordinates are in stretched canvas units. No simulated mouse events.
var game
var ui
var pad = Vector2.ZERO
var center = Vector2.ZERO
var hands = {}
var atlas_presses := {}
var buttons = []
var size = Vector2.ZERO
var inset = 0.
var inset_right := 36.0
var inset_top := 24.0
var inset_bottom := 40.0
var styles := {}
var cyan = Color("88ece4")
var amber = Color("ffd194")
var ink = Color("071627d9")
var last_state = []
var box_origin = Vector2.ZERO
const INPUT_PREFS = "user://touch_controls.cfg"
const SENSITIVITY := [0.67,1.0,1.42]
const SENS_NAMES := ["точный","обычный","быстрый"]
var stick_on_right := false
var sensitivity := 1
var pref := ConfigFile.new()


func _ready():
	ui = get_parent()
	game = ui.get_parent()
	if not game.smoke and pref.load(INPUT_PREFS) == OK:
		stick_on_right = bool(pref.get_value("touch","stick_on_right",false))
		sensitivity = clampi(int(pref.get_value("touch","sensitivity",1)),0,SENSITIVITY.size()-1)
	get_viewport().size_changed.connect(layout)
	layout()


func save_input_prefs() -> void:
	if game.smoke:
		return
	pref.set_value("touch","stick_on_right",stick_on_right)
	pref.set_value("touch","sensitivity",sensitivity)
	var error := pref.save(INPUT_PREFS)
	if error != OK:
		push_warning("Could not save controller preferences: "+error_string(error))


func layout():
	size = get_viewport_rect().size
	var clear = DisplayServer.get_display_safe_area()
	var screen = DisplayServer.screen_get_size()
	inset = 36.
	inset_right = 36.
	inset_top = 24.
	inset_bottom = 40.
	if OS.get_name() == "iOS" and screen.x > 0 and screen.y > 0 and clear.has_area():
		var ratio = size / Vector2(screen)
		inset = maxf(36., clear.position.x * ratio.x + 10.)
		inset_right = maxf(36., (screen.x-clear.end.x) * ratio.x + 10.)
		inset_top = maxf(20., clear.position.y * ratio.y + 6.)
		inset_bottom = maxf(40., (screen.y-clear.end.y) * ratio.y + 10.)
	elif game.args.has("--touch"):
		inset = 94.
		inset_right = 94.
	center = Vector2(size.x-inset_right-111 if stick_on_right else inset+111,size.y-inset_bottom-105)
	box_origin = (size - Vector2(852, 580)) * .5
	ui.panel.position = box_origin
	ui.aim.position = size * .5 - Vector2(10, 18)
	ui.info.get_parent().position = Vector2(inset, inset_top)
	ui.bar.get_parent().position = Vector2(inset, inset_top + 56)
	reset()
	refresh()


func reset():
	pad = Vector2.ZERO
	hands.clear()
	atlas_presses.clear()
	queue_redraw()


func held(key):
	return hands.values().has(key)


func add(key, text, x, y, w, h, tint = Color.WHITE):
	buttons.append([Rect2(x, y, w, h), key, text, tint])


func car_action() -> String:
	if not game.has_method("car_near") or not is_instance_valid(game.car):
		return ""
	if game.car.occupied:
		return "Выйти"
	return "В машину" if game.car_near() else ""


func refresh():
	var right = size.x - inset_right
	var bottom = size.y - inset_bottom
	buttons.clear()
	if ui.menu == "":
		# Actual hit rectangles remain generous (~48-56pt at a landscape
		# iPhone viewport), whereas the glyphs occupy only their centers.
		add(KEY_M,"Атлас",right - 258,inset_top,82,82,cyan)
		add(KEY_J,"Письмо",right - 171,inset_top,82,82,amber)
		add(KEY_ESCAPE,"Пауза",right - 84,inset_top,82,82)
		var first_action := buttons.size()
		var driving: bool = is_instance_valid(game.car) and game.car.occupied
		if driving:
			add(KEY_C,"Камера",right-226,bottom-112,108,108,cyan)
			add(KEY_SPACE,"Тормоз",right-112,bottom-112,108,108,amber)
		else:
			add(KEY_F,"Огонь",right-108,bottom-108,104,104,amber)
			add(KEY_R,"Нить",right-222,bottom-108,104,104,cyan)
			add(KEY_Q,"Рывок",right-336,bottom-108,104,104)
			add(KEY_SPACE,"Вверх" if game.flying else "Прыжок",right-108,bottom-222,104,104)
			add(KEY_V,"Сесть" if game.flying else "Крылья",right-222,bottom-222,104,104,cyan)
			if game.flying:
				add(KEY_Z,"Вниз",right-336,bottom-222,104,104)
		# Mirror just the action cluster, not the atlas or HUD. Adjust for
		# asymmetric iPhone cutouts so neither thumb ever sits in an inset.
		if stick_on_right:
			for i in range(first_action,buttons.size()):
				var rect: Rect2 = buttons[i][0]
				rect.position.x = inset+(size.x-rect.end.x)-inset_right
				buttons[i][0] = rect
		if not driving:
			add(-1, game.names[game.weapon - 1] + "  ›", size.x * .5 - 93, bottom - 68, 186, 68, amber)
		if not driving and game.wall_near():
			add(KEY_G, "Отцепиться" if game.wallwalk.active else "Стена", size.x*.5-93,bottom-228,186,74,cyan)
		var context := car_action()
		if not context.is_empty():
			add(KEY_E,context,size.x * .5 - 93,bottom - (68 if driving else 148),186,74,cyan)
	else:
		var a = box_origin
		add(KEY_ESCAPE, "×", a.x + 754, a.y + 14, 78, 72, amber)
		if ui.menu == "map":
			ui.body.text = "АТЛАС    /    Быстрый переход"
			for i in 6:
				add(
					KEY_1 + i,
					game.locations[i] if i < 5 else "Врата   %d / 6" % game.seals.size(),
					a.x + 30,
					a.y + 83 + 79 * i,
					394,
					72,
					cyan if i == 5 else Color.WHITE
				)
			add(KEY_7, "Баня", a.x + 476, a.y + 480, 162, 72, cyan)
			add(KEY_8, "Морозов", a.x + 646, a.y + 480, 166, 72, amber)
		elif ui.menu == "pause":
			ui.body.text = "ЧАС ПРИЛИВА     /     Пауза\n\nСтик для движения, свайп для обзора. Удерживай «Нить» для полёта. Камера сама возвращается за спину."
			var labels := ["Погода","Время суток","Музыка","Графика: " + game.quality_name(),
				"Стик: справа" if stick_on_right else "Стик: слева", "Обзор: " + SENS_NAMES[sensitivity]]
			for i in 6:
				add([KEY_P,KEY_T,KEY_K,KEY_B,-4,-5][i],labels[i],
					a.x+38+(i%2)*382,a.y+172+88*(i/2),368,80,cyan)
			if game.stage == 7:
				add(KEY_ENTER, "Начать заново", a.x + 38, a.y + 448, 368, 83)
			add(KEY_ESCAPE, "Продолжить", a.x + 420, a.y + 448, 368, 83, amber)
		else:
			ui.body.text = (
				(
					"ЭПИЛОГ"
					if game.stage == 7
					else "ПИСЬМО   %02d     /     22:37" % (game.stage + 1)
				)
				+ "\n\n"
				+ game.letter()
				+ "\n\n"
				+ task()
			)
			add(KEY_ESCAPE, "Закрыть", a.x + 420, a.y + 455, 368, 82, amber)
	queue_redraw()


func task():
	match game.stage:
		0:
			return "Метеор в башню  ·  Огонь"
		1:
			return "Выбери Откат  ·  Огонь"
		6:
			return "На площади выбери заклинание"
	return game.objective().replace("M →", "Атлас →")


func update_state():
	var state = [ui.menu, game.weapon, game.flying, game.stage, car_action(), game.wall_near(), game.wallwalk.active]
	if state != last_state:
		if not last_state.is_empty() and last_state[0] != ui.menu:
			reset()
		last_state = state
		refresh()
	if is_instance_valid(game.car) and game.car.occupied:
		ui.quest.text = "Стик: газ, задний ход и поворот"
		ui.bar.text = "%d км/ч    ·    Купе\n%s" % [roundi(absf(game.car.velocity)*3.6),
			"Остановись, чтобы выйти" if absf(game.car.velocity)>1.8 else "Можно выйти"]
		return
	ui.quest.text = task()
	ui.bar.text = (
		(
			"Щит %d  ·  Ур. %d  ·  %d XP  ·  %d/6\n"
			% [game.hp, game.level(), game.xp, game.seals.size()]
		)
		+ game.names[game.weapon - 1]
		+ ("   %.1f с" % game.cool if game.cool > 0 else "   ◆")
	)


func handle(e):
	if e is InputEventScreenTouch:
		if not e.pressed or e.canceled:
			if hands.get(e.index, 0) == -2:
				pad = Vector2.ZERO
			hands.erase(e.index)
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
			hands[e.index] = action
			if action == KEY_M:
				atlas_presses[e.index] = e.position
			elif action == -4:
				stick_on_right = not stick_on_right
				save_input_prefs()
				layout()
			elif action == -5:
				sensitivity = (sensitivity+1)%SENSITIVITY.size()
				save_input_prefs()
				refresh()
			elif action == -1:
				game.weapon = game.weapon % 5 + 1
			elif action in [KEY_P, KEY_T, KEY_K, KEY_B]:
				ui.toggle("")
				game.command(action)
			elif action != KEY_R and action != KEY_Z:
				game.command(action)
			update_state()
			queue_redraw()
			return
		if ui.menu != "":
			return
		if e.position.distance_to(center) < 155 and not held(-2):
			hands[e.index] = -2
			stick(e.position)
		elif not held(-3) and e.position.distance_to(center) >= 155:
			hands[e.index] = -3
	elif e is InputEventScreenDrag:
		if atlas_presses.has(e.index) and e.position.distance_to(atlas_presses[e.index]) > 20.:
			atlas_presses.erase(e.index)
			if not held(-3):
				hands[e.index] = -3
		var mode = hands.get(e.index, 0)
		if mode == -2:
			stick(e.position)
		if mode == -3 and ui.menu == "":
			var delta: Vector2 = -e.relative * (.0043*SENSITIVITY[sensitivity])
			if (game.flying or game.anchor != null) and Vector2(game.vel.x, game.vel.z).length_squared() > 9.0:
				game.chase.nudge(delta)
			else:
				game.yaw += delta.x
				game.pitch = clampf(game.pitch + delta.y, -1.27, 1.39)


func stick(point):
	pad = ((point - center) / 93.).limit_length()
	var magnitude: float = pad.length()
	pad = Vector2.ZERO if magnitude <= .11 else pad * ((magnitude - .11) / (.89 * magnitude))
	queue_redraw()


func path(p: Vector2, vertices: Array, c: Color, width := 2.1) -> void:
	var result := PackedVector2Array()
	for v in vertices:
		result.append(p+Vector2(v))
	draw_polyline(result,c,width,true)


func glyph(k: int, p: Vector2, color: Color) -> void:
	match k:
		KEY_M:
			path(p,[Vector2(-15,-10),Vector2(-6,-14),Vector2(6,-9),Vector2(15,-13),Vector2(15,10),Vector2(6,14),Vector2(-6,9),Vector2(-15,13),Vector2(-15,-10)],color)
			path(p,[Vector2(-6,-14),Vector2(-6,9)],color,1.6)
			path(p,[Vector2(6,-9),Vector2(6,14)],color,1.6)
		KEY_J:
			draw_rect(Rect2(p-Vector2(14,10),Vector2(28,20)),color,false,2.1)
			path(p,[Vector2(-14,-10),Vector2(0,0),Vector2(14,-10)],color)
		KEY_ESCAPE:
			for x in [-5,5]:
				draw_line(p+Vector2(x,-11),p+Vector2(x,11),color,3.4,true)
		KEY_F:
			draw_arc(p,11,0,TAU,32,color,2.0,true)
			for angle in [0.0,PI*.5,PI,PI*1.5]:
				var v := Vector2.from_angle(angle)
				draw_line(p+v*8,p+v*14,color,2.1,true)
		KEY_R:
			draw_arc(p,11,.15,PI*1.48,20,color,2.1,true)
			draw_arc(p+Vector2(5,-6),8,PI,TAU*1.18,26,color,1.9,true)
			path(p,[Vector2(-9,8),Vector2(-15,14)],color)
		KEY_C:
			draw_rect(Rect2(p-Vector2(15,10),Vector2(30,20)),color,false,2.)
			draw_circle(p,6,color,false,2.)
			draw_line(p+Vector2(-8,-13),p+Vector2(8,-13),color,3.)
		KEY_Q:
			path(p,[Vector2(2,-15),Vector2(-8,1),Vector2(1,1),Vector2(-2,15),Vector2(11,-4),Vector2(2,-4),Vector2(2,-15)],color)
		KEY_V:
			path(p,[Vector2(-2,6),Vector2(-14,-9),Vector2(-14,0),Vector2(-8,10),Vector2(0,15),Vector2(8,10),Vector2(14,0),Vector2(14,-9),Vector2(2,6)],color)
			draw_line(p+Vector2(0,-12),p+Vector2(0,14),color,1.6,true)
		KEY_SPACE,KEY_Z:
			if game.car.occupied:
				draw_circle(p,13,color,false,2.4,true)
				draw_line(p+Vector2(-4,-5),p+Vector2(-4,5),color,2.4,true)
				draw_line(p+Vector2(4,-5),p+Vector2(4,5),color,2.4,true)
			else:
				var y := -1. if k == KEY_Z else 1.
				path(p,[Vector2(-10,-1*y),Vector2(0,-11*y),Vector2(10,-1*y)],color)
				draw_line(p+Vector2(0,-11*y),p+Vector2(0,12*y),color,2.1,true)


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
		b[2],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,20,b[3])


func _draw():
	if ui.menu == "":
		var active: bool = held(-2)
		var distance := 74. if active else 61.
		draw_circle(center,distance,Color(0.025,.045,.05,.22 if active else .095))
		draw_arc(center,distance,0,TAU,80,Color(1,1,1,.34 if active else .16),1.3,true)
		for a in [0.,PI*.5,PI,PI*1.5]:
			var v := Vector2.from_angle(a)
			draw_line(center+v*(distance-7),center+v*distance,Color(1,1,1,.37),1.5,true)
		var knob: Vector2 = center+pad*58
		draw_circle(knob,27 if active else 24,Color(0.86,.90,.87,.27 if active else .13))
		draw_arc(knob,27 if active else 24,0,TAU,48,Color(1,1,1,.53 if active else .32),1.6,true)
	for b in buttons:
		var rect: Rect2 = b[0]
		var active: bool = held(b[1])
		if ui.menu != "" or b[1] in [-1,KEY_E,KEY_G]:
			var visual := rect
			if ui.menu=="":
				visual=Rect2(rect.position+Vector2(7,12),rect.size-Vector2(14,24))
			menu_button(visual,b,active)
			continue
		var p := rect.get_center()
		var is_primary: bool = b[1] in [KEY_F,KEY_R]
		var r := 35. if is_primary else 28.
		var fill := .64 if active else (.25 if is_primary else .18)
		var tint: Color = Color("fff6dd") if is_primary else Color("e3e9e4")
		draw_circle(p,r,Color(.035,.05,.057,fill))
		draw_arc(p,r,0.0,TAU,50,Color(tint.r,tint.g,tint.b,.60 if active else .27),1.25,true)
		glyph(b[1],p-Vector2(0,3),tint)
		draw_string(ThemeDB.fallback_font,p+Vector2(-46,r+15),str(b[2]),HORIZONTAL_ALIGNMENT_CENTER,92,15,Color("e3e9e4"))


func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		reset()


func simulate(id, position, down):
	var e = InputEventScreenTouch.new()
	e.index = id
	e.position = position
	e.pressed = down
	handle(e)


func press(key):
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
	press(-1)
	if game.weapon != 4:
		failures.append("selector")
	game.weapon = 3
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
	press(-4)
	if not stick_on_right or center.x <= size.x*.5:
		failures.append("mirrored stick")
	press(-5)
	if sensitivity != 2:
		failures.append("look sensitivity")
	press(-4)
	press(-5)
	press(-5)
	press(KEY_ESCAPE)
	game.travel(0)
