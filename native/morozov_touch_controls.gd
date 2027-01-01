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
var ACTIONS := {
	"VIEW": Vector2(.62,.12), "CITY": Vector2(.88, .12), "SKY": Vector2(.75, .12),
	"JUMP": Vector2(.88, .61), "RUN": Vector2(.73, .81),
	"USE": Vector2(.88, .82), "BREAK": Vector2(.66, .61),
	"REWIND": Vector2(.57, .82)
}
const TouchOverlay = preload("mobile/field.gd")

func configure(target: CharacterBody3D, force_touch := false) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = target
	set_enabled(force_touch or OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch"))

func set_enabled(value: bool) -> void:
	enabled = value
	visible = true
	set_process_input(value)
	if not value:
		reset_touches()
	if not is_instance_valid(overlay):
		overlay = TouchOverlay.new()
		overlay.controller = self
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.desktop = not enabled
	overlay.queue_redraw()

func stick_center(screen: Vector2) -> Vector2:
	return overlay.stick_pos if overlay else screen*Vector2(.15,.78)

func stick_radius(screen: Vector2) -> float:
	return 96.*overlay.hud_unit()*overlay.button_scale() if overlay else .105*screen.y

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
	if overlay.handle(event): return true
	var screen := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var index: int = event.index
		if not event.pressed or event.canceled:
			var key: String = touches.get(index, "")
			var tap: bool = menu_presses.has(index) and not event.canceled and event.position.distance_to(menu_presses[index]) <= 20.
			menu_presses.erase(index)
			if player.life: player.life.encounters.drag(index,event.position)
			if event.canceled and get_parent().has_node("MotionV2"):
				get_parent().get_node("MotionV2").cancel_touch()
			_release(index, event.canceled)
			if tap:
				_menu_action(key)
		elif not touches.has(index):
			_press(index, event.position, screen)
	elif event is InputEventScreenDrag and touches.has(event.index):
		if player.life: player.life.encounters.drag(event.index,event.position)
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
			player.apply_look(event.relative * preload("interface/options.gd").axis() * 1.35 * [0.67,1.,1.42][overlay.sense])
	else:
		return false
	if is_instance_valid(overlay):
		overlay.queue_redraw()
	return true

func _press(index: int, pos: Vector2, screen: Vector2) -> void:
	var scene = get_parent()
	if scene.mission != null and scene.mission.completed and not scene.districts.active and not player.flight.enabled and pos.distance_to(screen*ACTIONS.WING)>overlay.diameter("WING")*.5:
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
	if not player.flight.enabled and overlay.case_box.has_point(pos) and not overlay.book.action.is_empty():
		touches[index]="CASE"
		menu_presses[index]=pos
		return
	if not overlay.chart.aboard and stick_index == -1 and pos.distance_to(stick_center(screen)) < stick_radius(screen) * 1.08:
		stick_index = index
		touches[index] = "stick"
		_move_stick(pos, screen)
		return
	for key in ACTIONS:
		if key in ["WING","LID"] and not overlay.available(key): continue
		if pos.distance_to(screen*ACTIONS[key])<=overlay.diameter(key)*.5:
			if key in ["USE","REWIND","BREAK"]: overlay.sync()
			if not overlay.available(key):
				if look_index!=-1: touches[index]="guard"
				break
			if player.flight.enabled and key in overlay.Instruments.AIR:
				var role:String=overlay.Instruments.AIR[key][0]
				touches[index]=role
				if role=="RUSH": player.flight.pulse()
				return
			touches[index] = key
			if player.life and key in ["USE","REWIND"] and player.life.encounters.pending.is_empty():
				player.life.encounters.finger = index
				player.life.encounters.down = pos
			match key:
				"CITY", "SKY", "VIEW", "BAG","LOG","PAUSE","ATLAS","PREFS": menu_presses[index] = pos
				"WING": player.flight.toggle(player)
				"JUMP": player.touch_jump = player.is_physics_processing()
				"RUN": player.touch_sprint = true
				"USE": player.interact_aimed()
				"LID": player.toggle_panel()
				"LOW": player.posture(not player.crouched)
				"BREAK": player.damage_aimed()
				"REWIND": player.rewind_aimed()
			if player.life: player.life.encounters.finger = -1
			return
	if look_index == -1 and (pos.x < screen.x*.60 if overlay.mirror else pos.x > screen.x*.40):
		look_index = index
		touches[index] = "look"

func _menu_action(key: String) -> void:
	var scene = get_parent()
	if key=="CASE": overlay.extra()
	elif key=="PREFS": overlay.hub.open("settings")
	elif key in ["ATLAS","BAG","LOG","PAUSE"]:
		overlay.open(key)
	elif key == "VIEW":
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
	if role=="REWIND" and player.life: player.life.cancel_hold()
	touches.erase(index)
	if player.life: player.life.encounters.release(index,canceled)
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
	# Cancel deferred HUD releases together with their gameplay finger IDs.
	# Otherwise a contact begun before a camera/vehicle switch opens PhoneOS.
	if is_instance_valid(overlay): overlay.phone_taps.clear()
	if is_inside_tree() and get_parent().has_node("MotionV2"):
		get_parent().get_node("MotionV2").cancel_touch()
	if is_instance_valid(player) and player.life:
		player.life.cancel_hold()
		player.life.encounters.cancel()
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
		if overlay:
			overlay.active_touch = -1
			overlay.held_map = -1
		reset_touches()
