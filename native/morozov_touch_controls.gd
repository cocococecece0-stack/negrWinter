extends CanvasLayer
## Native multi-finger touch: independent analog movement, free look and
## actions. No reliance on mouse emulation (disabled in project.godot).
var player: CharacterBody3D
var enabled := false
var finished := false
var touches: Dictionary = {}
var menu_presses := {}
var stick_index := -1
var look_index := -1
var stick := Vector2.ZERO
var overlay: Control
const ACTIONS := {
	"VIEW": Vector2(.62,.12), "CITY": Vector2(.88, .12), "SKY": Vector2(.75, .12),
	"JUMP": Vector2(.88, .61), "RUN": Vector2(.73, .81),
	"USE": Vector2(.88, .82), "BREAK": Vector2(.66, .61),
	"REWIND": Vector2(.57, .82)
}
const LABELS := {"VIEW": "ВИД", "CITY": "ГОРОД", "SKY": "НЕБО", "JUMP": "↑", "RUN": "БЕГ", "USE": "ДЕЙСТ.", "BREAK": "УДАР", "REWIND": "ОТКАТ"}

class TouchOverlay extends Control:
	var controller: CanvasLayer
	func _draw() -> void:
		if not is_instance_valid(controller):
			return
		if controller.finished:
			return
		var screen := size
		var r: float = controller.stick_radius(screen)
		var center: Vector2 = controller.stick_center(screen)
		draw_circle(center, r, Color(.06, .11, .16, .46))
		draw_arc(center, r, 0., TAU, 48, Color(.62, .78, .86, .58), 2., true)
		draw_circle(center + controller.stick * r, r * .42, Color(.75, .87, .92, .65))
		var font := ThemeDB.fallback_font
		for action in controller.ACTIONS:
			var pos: Vector2 = screen * controller.ACTIONS[action]
			var radius: float = controller.button_radius(screen)
			var active: bool = controller.touches.values().has(action)
			draw_circle(pos, radius, Color(.23, .43, .48, .78) if active else Color(.06, .12, .17, .63))
			draw_arc(pos, radius, 0., TAU, 40, Color(.61, .78, .83, .7), 2., true)
			var text: String = controller.LABELS[action]
			if action == "SKY" and controller.get_parent().districts.active: text = "КАРТА"
			var font_size := maxi(12, roundi(radius * .40))
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string(font, pos + Vector2(-width * .5, font_size * .32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(.90, .95, .97))

func configure(target: CharacterBody3D, force_touch := false) -> void:
	player = target
	set_enabled(force_touch or OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch"))

func set_enabled(value: bool) -> void:
	enabled = value
	visible = value
	set_process_input(value)
	if not value:
		reset_touches()
	if value and not is_instance_valid(overlay):
		overlay = TouchOverlay.new()
		overlay.controller = self
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.resized.connect(reset_touches)

func stick_center(screen: Vector2) -> Vector2:
	return screen * Vector2(.15, .78)

func stick_radius(screen: Vector2) -> float:
	return minf(screen.x, screen.y) * .105

func button_radius(screen: Vector2) -> float:
	return minf(screen.x, screen.y) * .058

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if handle_touch(event):
			get_viewport().set_input_as_handled()

func handle_touch(event: InputEvent) -> bool:
	if not enabled or not is_instance_valid(player):
		return false
	var transit = get_parent().transit
	if transit != null and transit.opened:
		if event is InputEventScreenTouch and event.pressed and not event.canceled:
			transit.handle(event.position)
		return true
	var screen := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var index: int = event.index
		if not event.pressed or event.canceled:
			var key: String = touches.get(index, "")
			var tap: bool = menu_presses.has(index) and not event.canceled and event.position.distance_to(menu_presses[index]) <= 20.
			menu_presses.erase(index)
			_release(index, event.canceled)
			if tap:
				_menu_action(key)
		elif not touches.has(index):
			_press(index, event.position, screen)
	elif event is InputEventScreenDrag and touches.has(event.index):
		var role: String = touches[event.index]
		if menu_presses.has(event.index) and event.position.distance_to(menu_presses[event.index]) > 20.:
			menu_presses.erase(event.index)
			if look_index == -1:
				look_index = event.index
				touches[event.index] = "look"
				role = "look"
		if role == "stick":
			_move_stick(event.position, screen)
		elif role == "look":
			player.apply_look(event.relative * 1.35)
	else:
		return false
	if is_instance_valid(overlay):
		overlay.queue_redraw()
	return true

func _press(index: int, pos: Vector2, screen: Vector2) -> void:
	var scene = get_parent()
	if scene.mission != null and scene.mission.completed and not scene.districts.active:
		var hud = scene.get_node("MissionHUD")
		if hud.explore_label.get_global_rect().has_point(pos):
			scene.transit.toggle()
			return
		if hud.replay_label.get_global_rect().has_point(pos):
			scene.call_deferred("start_replay")
			return
		if hud.city_label.get_global_rect().has_point(pos):
			scene.call_deferred("return_to_city")
		return
	if stick_index == -1 and pos.distance_to(stick_center(screen)) < stick_radius(screen) * 1.6:
		stick_index = index
		touches[index] = "stick"
		_move_stick(pos, screen)
		return
	for key in ACTIONS:
		if pos.distance_to(screen * ACTIONS[key]) <= button_radius(screen) * 1.25:
			touches[index] = key
			match key:
				"CITY", "SKY", "VIEW": menu_presses[index] = pos
				"JUMP": player.touch_jump = player.is_physics_processing()
				"RUN": player.touch_sprint = true
				"USE": player.interact_aimed()
				"BREAK": player.damage_aimed()
				"REWIND": player.rewind_aimed()
			return
	if look_index == -1 and pos.x > screen.x * .40:
		look_index = index
		touches[index] = "look"

func _menu_action(key: String) -> void:
	var scene = get_parent()
	if key == "VIEW":
		player.toggle_view()
	elif key == "CITY":
		scene.call_deferred("return_to_city")
	elif scene.districts.active:
		scene.transit.toggle()
	else:
		var weather = scene.get_node("Weather")
		weather.set_weather(weather.mode + 1)

func _release(index: int, canceled: bool) -> void:
	if not touches.has(index):
		return
	var role: String = touches[index]
	touches.erase(index)
	match role:
		"stick":
			stick_index = -1
			stick = Vector2.ZERO
			player.touch_move = Vector2.ZERO
		"look": look_index = -1
		"RUN": player.touch_sprint = touches.values().has("RUN")
		"JUMP":
			if canceled and not touches.values().has("JUMP"):
				player.touch_jump = false

func _move_stick(pos: Vector2, screen: Vector2) -> void:
	stick = ((pos - stick_center(screen)) / maxf(1.0, stick_radius(screen))).limit_length(1.0)
	var magnitude := stick.length()
	player.touch_move = stick.normalized() * clampf((magnitude - .12) / .88, 0.0, 1.0)

func reset_touches() -> void:
	menu_presses.clear()
	touches.clear()
	stick_index = -1
	look_index = -1
	stick = Vector2.ZERO
	if is_instance_valid(player):
		player.touch_move = Vector2.ZERO
		player.touch_sprint = false
		player.touch_jump = false
	if is_instance_valid(overlay):
		overlay.queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		reset_touches()
