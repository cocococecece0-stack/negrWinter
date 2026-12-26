extends CanvasLayer
## iPhone-first touch controls; shown only on mobile platforms.
var player: CharacterBody3D
var held: Dictionary = {}
var buttons: Dictionary = {}

func configure(target: CharacterBody3D) -> void:
	player = target

func _ready() -> void:
	if not OS.has_feature("mobile"):
		visible = false
		set_process(false)
		return
	var actions := {"W": Vector2(0, -1), "A": Vector2(-1, 0), "S": Vector2(0, 1), "D": Vector2(1, 0)}
	for key in actions:
		held[key] = false
	var layout := {
		"W": Vector2(0.13, 0.67), "A": Vector2(0.05, 0.78),
		"S": Vector2(0.13, 0.85), "D": Vector2(0.21, 0.78),
		"JUMP": Vector2(0.85, 0.70), "RUN": Vector2(0.74, 0.82),
		"USE": Vector2(0.88, 0.84), "BREAK": Vector2(0.66, 0.69),
		"REWIND": Vector2(0.54, 0.83)
	}
	for key in layout:
		var button := Button.new()
		button.text = key
		button.custom_minimum_size = Vector2(76, 66)
		button.position = get_viewport().get_visible_rect().size * layout[key]
		button.modulate.a = 0.72
		button.focus_mode = Control.FOCUS_NONE
		button.button_down.connect(_pressed.bind(key))
		button.button_up.connect(_released.bind(key))
		add_child(button)
		buttons[key] = button
	get_viewport().size_changed.connect(_layout_buttons.bind(layout))

func _layout_buttons(layout: Dictionary) -> void:
	var screen := get_viewport().get_visible_rect().size
	for key in buttons:
		buttons[key].position = screen * layout[key]

func _pressed(key: String) -> void:
	if not is_instance_valid(player):
		return
	match key:
		"W", "A", "S", "D":
			held[key] = true
			_update_move()
		"JUMP": player.touch_jump = true
		"RUN": player.touch_sprint = true
		"USE": player.interact_aimed()
		"BREAK": player.damage_aimed()
		"REWIND": player.rewind_aimed()

func _released(key: String) -> void:
	if not is_instance_valid(player):
		return
	match key:
		"W", "A", "S", "D":
			held[key] = false
			_update_move()
		"JUMP": player.touch_jump = false
		"RUN": player.touch_sprint = false

func _update_move() -> void:
	var direction := Vector2.ZERO
	for key in held:
		if held[key]:
			match key:
				"W": direction.y -= 1.0
				"S": direction.y += 1.0
				"A": direction.x -= 1.0
				"D": direction.x += 1.0
	player.touch_move = direction.normalized()
