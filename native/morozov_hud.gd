extends CanvasLayer
## Readable mission HUD in landscape, with debug information on F7 instead
## of obscuring the level. All widgets ignore player look/touch input.
var finish: PanelContainer
var explore_label: Label
var replay_label: Label
var city_label: Label
var summary: Label
var objective_label: Label
var target_label: Label
var crosshair: Label
var player: CharacterBody3D
var mission: Node
var structure: Node3D
var interiors: Node3D
var root: Control
var panel: PanelContainer

func configure(p: CharacterBody3D, m: Node, s: Node3D, i: Node3D) -> void:
	player = p
	mission = m
	structure = s
	interiors = i
	_build()

func _build() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(.035, .065, .09, .66)
	style.border_color = Color(.43, .62, .68, .50)
	style.border_width_left = 3
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	objective_label = Label.new()
	objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 18)
	objective_label.add_theme_color_override("font_color", Color("e3edf1"))
	panel.add_child(objective_label)
	target_label = Label.new()
	target_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_label.add_theme_font_size_override("font_size", 16)
	target_label.add_theme_constant_override("outline_size", 5)
	target_label.add_theme_color_override("font_outline_color", Color(.03, .06, .09, .95))
	root.add_child(target_label)
	crosshair = Label.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.text = "+"
	crosshair.hide()
	crosshair.modulate=Color("e4c58ab5")
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.add_theme_font_size_override("font_size", 15)
	crosshair.add_theme_constant_override("outline_size", 3)
	crosshair.add_theme_color_override("font_outline_color", Color(.05, .08, .10, .80))
	root.add_child(crosshair)
	_build_finish()
	root.resized.connect(_layout)
	_layout()

func _build_finish() -> void:
	finish = PanelContainer.new()
	root.add_child(finish)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0e202bf5")
	style.border_width_top = 3
	style.border_color = Color("87cac2")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	finish.add_theme_stylebox_override("panel", style)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	finish.add_child(rows)
	var title := Label.new()
	title.text = "Морозов  /  Сигнал передан"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("a1ded3"))
	rows.add_child(title)
	summary = Label.new()
	summary.add_theme_font_size_override("font_size", 17)
	rows.add_child(summary)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	rows.add_child(actions)
	var mobile: bool = get_parent().get_node("TouchControls").enabled
	city_label = _choice(actions, "В город" if mobile else "F8   В город", Color("275f62"))
	replay_label = _choice(actions, "Повторить" if mobile else "Enter   Повторить", Color("304352"))
	explore_label = _choice(rows, "Исследовать районы" if mobile else "M   Исследовать районы", Color("275f62"))
	finish.hide()

func _choice(row: Container, caption: String, color: Color) -> Label:
	var label := Label.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	label.add_theme_stylebox_override("normal", style)
	label.custom_minimum_size = Vector2(206, 64)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = caption
	row.add_child(label)
	return label

static func safe_origin(canvas: Vector2, display: Vector2i, safe: Rect2i) -> Vector2:
	var corner := Vector2(maxf(24, canvas.x * .045), maxf(18, canvas.y * .042))
	if display.x > 0 and display.y > 0 and safe.has_area():
		var margin := Vector2(safe.position) * canvas / Vector2(display)
		corner = corner.max(margin + Vector2(10,6))
	return corner

func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	finish.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	if OS.get_name()=="iOS":
		panel.position = safe_origin(screen,DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area())
	elif OS.get_cmdline_user_args().has("--touch"):
		panel.position = safe_origin(screen,Vector2i(2436,1125),Rect2i(132,0,2172,1062))
	else:
		panel.position = safe_origin(screen,Vector2i.ZERO,Rect2i())
	panel.size = Vector2(minf(520, screen.x * .56), 0)
	crosshair.size = Vector2(28, 28)
	crosshair.position = (screen - crosshair.size) * .5
	target_label.size = Vector2(screen.x * .64, 30)
	target_label.position = Vector2(screen.x * .18, screen.y * .5 + 31)

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or mission == null:
		return
	var failed: bool = player.world.save_failed
	var city = get_parent().districts
	var pad=get_parent().get_node("TouchControls")
	var handheld:bool=pad.enabled
	var stream=player.interior_world
	var suppressed:bool=stream!=null and stream.prompts_suppressed()
	var interior_owns_hint:bool=stream!=null and stream.inside and stream.hint!=null and stream.hint.is_visible_in_tree()
	var close:bool=not suppressed and not get_tree().paused and not finish.visible and not pad.finished and player.camera.current and not player.driver and not player.passenger
	close=close and (not player.shoulder or not player.shoulder.enabled) and player.ray.is_colliding()
	crosshair.visible=close and player.camera.global_position.distance_squared_to(player.ray.get_collision_point())<=16. and not player.aimed_id().is_empty()
	panel.visible = not handheld and not finish.visible
	target_label.visible = panel.visible and not suppressed and not interior_owns_hint
	if city.active:
		objective_label.text = city.status()
		if failed: objective_label.text += "\nОшибка записи"
		target_label.text = "" if get_parent().get_node("TouchControls").enabled else "M   Карта маршрутов     F8   В город"
		return
	if mission.completed:
		if not finish.visible:
			finish.show()
			crosshair.hide()
			target_label.hide()
			panel.hide()
			get_parent().get_node("TouchControls").finished = true
			get_parent().get_node("TouchControls").reset_touches()
			player.set_physics_process(false)
			player.set_process_unhandled_input(false)
			_layout()
		summary.text = "Ошибка сохранения. Повтори выход в город." if failed else "Все четыре цели выполнены.\nПри повторе исходный результат сохранится."
		return
	var destination := Vector3(0, 1, -7)
	match mission.stage:
		1: destination = Vector3(-5, 1, 12)
		2: destination = Vector3(0, 1, 0)
		3: destination = Vector3(0, 1, 19)
	var distance := player.global_position.distance_to(destination)
	objective_label.text = "%s\nДо цели: %.1f м" % [mission.objective, distance]
	if failed:
		objective_label.text += "\nНе удалось сохранить прогресс"
	elif get_parent().replay:
		objective_label.text += "\nПовтор · без записи прогресса"
	var id: String = player.aimed_id()
	var touch := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	if player.rewind_target() == player.last_breach and not player.last_breach.is_empty():
		target_label.text = "Откат обрушения" if touch else "[R] Восстановить пролёт"
	elif id.is_empty():
		target_label.text = ""
	elif interiors.devices.has(id):
		target_label.text = "Использовать / Откат" if touch else "[E] Использовать  [R] Откат"
		if id==interiors.POWER and not touch:
			target_label.text="[U] %s щит     [E] %s питание"%["Закрыть" if interiors.cover_open else "Открыть","Выключить" if interiors.powered else "Включить"]
	elif structure.nodes.has(id):
		target_label.text = "Разрушить / Откат" if touch else "[F] Разрушить  [R] Откат"
	else:
		target_label.text = ""

func explore() -> void:
	finish.hide()
	panel.show()
	target_label.show()
	crosshair.hide()
	_layout()
