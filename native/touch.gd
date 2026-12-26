extends Node2D

# Coordinates are in stretched canvas units. No simulated mouse events.
var game
var ui
var pad = Vector2.ZERO
var center = Vector2.ZERO
var hands = {}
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
	center = Vector2(size.x-inset_right-123 if stick_on_right else inset+123,size.y-inset_bottom-122)
	box_origin = (size - Vector2(852, 580)) * .5
	ui.panel.position = box_origin
	ui.aim.position = size * .5 - Vector2(10, 18)
	ui.info.get_parent().position = Vector2(inset, inset_top)
	ui.bar.get_parent().position = Vector2(inset, inset_top + 84)
	reset()
	refresh()


func reset():
	pad = Vector2.ZERO
	hands.clear()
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
		add(KEY_M, "Атлас", right - 364, inset_top, 116, 75, cyan)
		add(KEY_J, "Письмо", right - 238, inset_top, 134, 75, amber)
		add(KEY_ESCAPE, "Ⅱ", right - 94, inset_top, 94, 75)
		var first_action := buttons.size()
		var driving: bool = is_instance_valid(game.car) and game.car.occupied
		if driving:
			add(KEY_SPACE,"Тормоз",right - 166,bottom - 168,150,138,amber)
		else:
			add(KEY_F, "Огонь", right - 155, bottom - 162, 144, 144, amber)
			add(KEY_V, "Сесть" if game.flying else "Взлёт", right - 147, bottom - 267, 130, 91, cyan)
			add(KEY_R, "Нить", right - 276, bottom - 217, 110, 106, cyan)
			add(KEY_Q, "Рывок", right - 285, bottom - 98, 119, 91)
			add(KEY_SPACE, "Вверх" if game.flying else "Прыжок", right - 154, bottom - 371, 138, 90)
			if game.flying:
				add(KEY_Z, "Вниз", right - 280, bottom - 323, 110, 92)
		# Mirror just the action cluster, not the atlas or HUD. Adjust for
		# asymmetric iPhone cutouts so neither thumb ever sits in an inset.
		if stick_on_right:
			for i in range(first_action,buttons.size()):
				var rect: Rect2 = buttons[i][0]
				rect.position.x = inset+(size.x-rect.end.x)-inset_right
				buttons[i][0] = rect
		if not driving:
			add(-1, game.names[game.weapon - 1] + "  ›", size.x * .5 - 106, bottom - 82, 212, 80, amber)
		if not driving and game.wall_near():
			add(KEY_G, "Отцепиться" if game.wallwalk.active else "Стена", size.x*.5-106, bottom-262,212,76,cyan)
		var context := car_action()
		if not context.is_empty():
			add(KEY_E,context,size.x * .5 - 106,bottom - (82 if driving else 172),212,76,cyan)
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
			add(KEY_7, "Баня Pacific Steam", a.x + 476, a.y + 480, 336, 72, cyan)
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
			"ЩИТ  %d     •     УР. %d     •     %d XP     •     ПЕЧАТИ  %d/6\n"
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
			queue_redraw()
			return
		if hands.has(e.index):
			return  # duplicate press for an already captured finger
		for b in buttons:
			if not b[0].has_point(e.position):
				continue
			var action = b[1]
			hands[e.index] = action
			if action == -4:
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


func _draw():
	if ui.menu == "":
		draw_circle(center, 110, Color("07162788"))
		draw_arc(center, 109, 0, TAU, 80, Color("a0eded95"), 2, true)
		draw_circle(center + pad * 75, 44, Color("a8efeea0"))
		draw_arc(center + pad * 75, 44, 0, TAU, 48, cyan, 2, true)
	for b in buttons:
		var rect = b[0]
		var key := str(b[1]) + ("+" if held(b[1]) else "-")
		if not styles.has(key):
			var style := StyleBoxFlat.new()
			style.bg_color = Color("286875e6") if held(b[1]) else ink
			style.border_color = b[3] * Color(1, 1, 1, .73)
			style.set_border_width_all(2)
			style.set_corner_radius_all(72 if b[1] == KEY_F else 25)
			styles[key] = style
		draw_style_box(styles[key], rect)
		var font_size = 28 if b[1] == KEY_F else 23
		draw_string(
			ThemeDB.fallback_font,
			rect.position + Vector2(0, rect.size.y * .5 + font_size * .34),
			b[2],
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			font_size,
			b[3]
		)


func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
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
