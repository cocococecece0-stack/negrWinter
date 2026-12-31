extends CanvasLayer
var game
var touch
var quest
var info
var aim
var pin
var bar
var hint: Label
var body
var panel
var atlas = preload("res://native/atlas.gd").new()
var hub=preload("interface/hub.gd").new()
var menu = ""
var _next_paint := 0
var status_frame: Panel
var shield_meter: ProgressBar
var gold = Color("d7c8aa")
var blue = Color("b7d0cf")


func plaque(pos, size):
	var p = Panel.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color("1d1c1cef")
	style.border_color = Color("b5c0b33d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", style)
	add_child(p)
	p.position = pos
	p.size = size
	return p


func label(parent, pos, size, font, color = Color.WHITE):
	var l = Label.new()
	parent.add_child(l)
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l


func _ready():
	game = get_parent()
	var p = plaque(Vector2(26, 24), Vector2(342, 54))
	info = label(p, Vector2(12, 6), Vector2(318, 18), 12, gold)
	quest = label(p, Vector2(12, 25), Vector2(320, 24), 15)
	aim = label(self, Vector2(630, 342), Vector2(20, 30), 20)
	aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim.hide()
	pin = label(self, Vector2.ZERO, Vector2(130, 35), 15, gold)
	pin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer = plaque(Vector2(26,638),Vector2(292,48))
	status_frame=footer
	var fill := StyleBoxFlat.new()
	fill.bg_color=Color("b5c2ac")
	fill.set_corner_radius_all(2)
	var empty:=StyleBoxFlat.new()
	empty.bg_color=Color("687b7977")
	empty.set_corner_radius_all(2)
	shield_meter=ProgressBar.new()
	shield_meter.show_percentage=false
	shield_meter.add_theme_stylebox_override("fill",fill)
	shield_meter.add_theme_stylebox_override("background",empty)
	footer.add_child(shield_meter)
	shield_meter.position=Vector2(12,6)
	shield_meter.size=Vector2(87,3)
	bar=label(footer,Vector2(12,11),Vector2(268,31),13)
	hint = label(self, Vector2(905, 662), Vector2(350, 40), 15)
	hint.text = "V   Крылья      R   Нить      M   Атлас      Esc   Меню"
	panel = plaque(Vector2(214, 68), Vector2(852, 580))
	var modal_style=panel.get_theme_stylebox("panel").duplicate()
	modal_style.bg_color=Color("242324f2")
	panel.add_theme_stylebox_override("panel",modal_style)
	body = label(panel, Vector2(38, 28), Vector2(776, 524), 20)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(atlas)
	atlas.game = game
	atlas.position = Vector2(476, 86)
	atlas.hide()
	panel.hide()
	if game.mobile:
		hint.hide()
		touch = preload("res://native/touch.gd").new()
		add_child(touch)
		touch.update_state()

	hub.host=self
	add_child(hub)

func _input(event):
	if game.smoke or hub.visible or not game.ready_to_play: return
	if event is InputEventKey and event.pressed and not event.echo and menu=="" and event.keycode in [KEY_N,KEY_I,KEY_J,KEY_F2]:
		hub.open({KEY_N:"phone",KEY_I:"items",KEY_J:"people",KEY_F2:"settings"}[event.keycode])
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_F1 or (event.keycode==KEY_ESCAPE and menu=="" and not game.mobile)):
		hub.open("pause")
		get_viewport().set_input_as_handled()

func toggle(which):
	if menu=="" and which in ["bag","log","phone","settings"]:
		game.focus.clear()
		hub.open({"bag":"items","log":"people","phone":"phone","settings":"settings"}[which])
		return
	menu = which if menu == "" else ""
	aim.hide()
	pin.hide()
	if menu!="": game.focus.clear()
	panel.visible = menu != ""
	atlas.visible = menu=="map"
	atlas.activate(atlas.visible)
	if atlas.visible: atlas.board.pitch=51.
	if not game.mobile:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
	if not panel.visible and touch:
		touch.update_state()
	if not panel.visible:
		return
	atlas.visible = menu == "map"
	body.size.x = 420 if atlas.visible else 776
	if menu == "map":
		atlas.queue_redraw()
		body.text = "АТЛАС    /    2,16 × 2,16 км\n\n"
		for i in game.locations.size():
			body.text += (
				str(i + 1)
				+ "     "
				+ game.locations[i]
				+ "    ·    "
				+ str(roundi(game.hero.position.distance_to(game.points[i])))
				+ " м\n"
			)
		body.text += (
			"\n6     Небесные врата   ·   "
			+ str(game.seals.size())
			+ " / 6\n7     Баня Pacific Steam\n8     Морозов · зимняя миссия\n\nНажми цифру для перехода. Пройди сквозь каждые врата, чтобы открыть третий финал.\n\nM    Вернуться"
		)
	elif menu == "log":
		body.text = (
			(
				"ПИСЬМО   %02d     /     ПРИЁМНИК                         22:37\n\n"
				% min(7, game.stage + 1)
			)
			+ game.letter()
			+ "\n\n"
			+ game.objective()
			+ "\n\nJ    Закрыть"
		)
	else:
		body.text = "NEGRWINTER    /    ЧАС ПРИЛИВА\n\nWASD    Движение         Shift    Ускорение         Пробел    Прыжок / вверх\nV    Крылья        Z    Вниз        R    Держать нить        G    Стена        Q    Рывок\n1    РПГ        2    Карабин        3    Метеор        4    Откат        5    Молния\nЛКМ или F    Огонь          Колесо мыши    Смена оружия\nM    Атлас и переходы          J    Письмо        H    Скрыть интерфейс\nP    Погода           T    Время суток           K    Музыка\nB    Графика: %s           F11    Полный экран\n\nПрогресс сохраняется автоматически.\n\nEsc    Продолжить                      End    Выйти" % game.quality_name()
		if game.stage == 7:
			body.text += "\nEnter    Начать историю заново"

	if touch:
		touch.update_state()


func paint():
	var now := Time.get_ticks_msec()
	if now < _next_paint:
		return
	_next_paint = now + 65
	aim.hide()
	info.text = "ПИСЬМО  %02d / 07    •    " % min(7, game.stage + 1) + game.chapters[game.stage]
	quest.text = game.objective()
	bar.text = (
		(
			"Здоровье %d  ·  Ур. %d  ·  Опыт %d  ·  %d/6\n"
			% [game.hp, game.level(), game.xp, game.seals.size()]
		)
		+ str(game.weapon)
		+ "   "
		+ game.names[game.weapon - 1]
		+ ("   %.1f с" % game.cool if game.cool > 0 else "    ◆")
		+ "     J"
	)
	if touch:
		touch.update_state()
	elif game.has_method("car_near") and is_instance_valid(game.car) and (game.car.occupied or game.car_near()):
		hint.text = "WASD   Руль и газ   •   Пробел   Тормоз   •   X   Ручник\nL   Фары   •   C   Камера   •   E   Выйти после остановки" if game.car.occupied else ("E   Сменить автомобиль" if game.car.selector(game.hero.position) else "E   Сесть в "+game.car.spec.name+"   •   Смена у багажника")
		if not game.car.occupied and game.car.spec.key=="courier":
			var cargo: String = game.car.cargo_action(game.hero.position)
			if cargo!="": hint.text = "E   "+cargo+"   •   Слева ремни, справа лоток"
			elif game.car.coach.extended(): hint.text = "Подойди к заднему углу   •   Слева ремни, справа лоток"
			else: hint.text += "\nГруз   •   У заднего угла фургона"
	else:
		hint.text = "V   Крылья      R   Нить      M   Атлас      Esc   Меню"
	shield_meter.value=game.hp
	shield_meter.visible=not game.car.occupied
	var dest = game.goal()
	pin.visible = dest != null and menu == "" and not touch
	if pin.visible:
		var d = game.hero.position.distance_to(dest)
		pin.text = "◇   " + str(roundi(d)) + " м"
		var pt = game.cam.unproject_position(dest)
		if game.cam.is_position_behind(dest):
			pt = Vector2(
				(
					85
					if (game.cam.to_local(dest)).x < 0
					else get_viewport().get_visible_rect().size.x - 85
				),
				350
			)
		pin.position = (
			pt.clamp(Vector2(80, 50), get_viewport().get_visible_rect().size - Vector2(80, 115))
			- Vector2(65, 42)
		)

# Momentary rear camera. Reuses the primary view and its culling budget.
func rear_view(camera:Camera3D,car:Node3D) -> bool:
	if menu!="" or not ((touch and touch.held(touch.REAR)) or Input.is_key_pressed(KEY_BACKSPACE)): return false
	camera.global_transform=car.global_transform*Transform3D(Basis(Vector3.UP,PI),Vector3(0,1.56,1.84))
	return true
