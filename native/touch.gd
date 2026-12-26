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
var cyan = Color("88ece4")
var amber = Color("ffd194")
var ink = Color("071627d9")
var last_state = []
var box_origin = Vector2.ZERO


func _ready():
	ui = get_parent()
	game = ui.get_parent()
	get_viewport().size_changed.connect(layout)
	layout()


func layout():
	size = get_viewport_rect().size
	var clear = DisplayServer.get_display_safe_area()
	var screen = DisplayServer.screen_get_size()
	inset = 36.
	if OS.get_name() == "iOS" and screen.x > 0 and clear.size.x > 0:
		inset = maxf(36., maxi(clear.position.x, screen.x - clear.end.x) * size.x / screen.x + 10.)
	elif game.args.has("--touch"):
		inset = 94.
	center = Vector2(inset + 123, size.y - 166)
	box_origin = (size - Vector2(852, 580)) * .5
	ui.panel.position = box_origin
	ui.aim.position = size * .5 - Vector2(10, 18)
	ui.info.get_parent().position = Vector2(inset, 24)
	ui.bar.get_parent().position = Vector2(inset, 108)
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


func refresh():
	var right = size.x - inset
	var bottom = size.y - 48
	buttons.clear()
	if ui.menu == "":
		add(KEY_M, "Атлас", right - 364, 24, 116, 75, cyan)
		add(KEY_J, "Письмо", right - 238, 24, 134, 75, amber)
		add(KEY_ESCAPE, "Ⅱ", right - 94, 24, 94, 75)
		add(KEY_F, "Огонь", right - 155, bottom - 162, 144, 144, amber)
		add(KEY_V, "Сесть" if game.flying else "Взлёт", right - 147, bottom - 267, 130, 91, cyan)
		add(KEY_R, "Нить", right - 276, bottom - 217, 110, 106, cyan)
		add(KEY_Q, "Рывок", right - 285, bottom - 98, 119, 91)
		add(KEY_SPACE, "Вверх" if game.flying else "Прыжок", right - 154, bottom - 371, 138, 90)
		if game.flying:
			add(KEY_Z, "Вниз", right - 280, bottom - 323, 110, 92)
		add(-1, game.names[game.weapon - 1] + "  ›", size.x * .5 - 106, bottom - 82, 212, 80, amber)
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
		elif ui.menu == "pause":
			ui.body.text = "ЧАС ПРИЛИВА     /     Пауза\n\nСтик слева отвечает за движение. Для ускорения отведи его до края. Веди пальцем по свободной части экрана, чтобы осмотреться. Удерживай «Нить» для раскачки. Нажми на название заклинания внизу для смены."
			for i in 4:
				add(
					[KEY_P, KEY_T, KEY_K, KEY_B][i],
					["Погода", "Время суток", "Музыка", "Графика"][i],
					a.x + 38 + (i % 2) * 382,
					a.y + 243 + 94 * (i / 2),
					368,
					82,
					cyan
				)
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
	var state = [ui.menu, game.weapon, game.flying, game.stage]
	if state != last_state:
		if not last_state.is_empty() and last_state[0] != ui.menu:
			reset()
		last_state = state
		refresh()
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
		for b in buttons:
			if not b[0].has_point(e.position):
				continue
			var action = b[1]
			hands[e.index] = action
			if action == -1:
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
		else:
			hands[e.index] = -3
	elif e is InputEventScreenDrag:
		var mode = hands.get(e.index, 0)
		if mode == -2:
			stick(e.position)
		if mode == -3 and ui.menu == "":
			game.yaw -= e.relative.x * .0043
			game.pitch = clampf(game.pitch - e.relative.y * .0043, -1.27, 1.39)


func stick(point):
	pad = ((point - center) / 93.).limit_length()
	if pad.length() < .11:
		pad = Vector2.ZERO
	queue_redraw()


func _draw():
	if ui.menu == "":
		draw_circle(center, 110, Color("07162788"))
		draw_arc(center, 109, 0, TAU, 80, Color("a0eded95"), 2, true)
		draw_circle(center + pad * 75, 44, Color("a8efeea0"))
		draw_arc(center + pad * 75, 44, 0, TAU, 48, cyan, 2, true)
	for b in buttons:
		var rect = b[0]
		var style = StyleBoxFlat.new()
		style.bg_color = Color("286875e6") if held(b[1]) else ink
		style.border_color = b[3] * Color(1, 1, 1, .73)
		style.set_border_width_all(2)
		style.set_corner_radius_all(72 if b[1] == KEY_F else 25)
		draw_style_box(style, rect)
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
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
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
	game.travel(0)
