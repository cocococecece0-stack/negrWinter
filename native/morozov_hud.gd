extends CanvasLayer
## Minimal mission HUD: crosshair, contextual target and objective distance.
var objective_label: Label
var target_label: Label
var crosshair: Label
var player: CharacterBody3D
var mission: Node
var structure: Node3D
var interiors: Node3D

func configure(p: CharacterBody3D, m: Node, s: Node3D, i: Node3D) -> void:
	player = p
	mission = m
	structure = s
	interiors = i
	_build()

func _build() -> void:
	objective_label = Label.new()
	objective_label.position = Vector2(20, 190)
	objective_label.add_theme_font_size_override("font_size", 19)
	add_child(objective_label)
	target_label = Label.new()
	target_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	target_label.position = Vector2(-170, -100)
	target_label.custom_minimum_size = Vector2(340, 30)
	target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(target_label)
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-6, -12)
	crosshair.add_theme_font_size_override("font_size", 26)
	add_child(crosshair)

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or mission == null:
		return
	var destination := Vector3(0, 1, -7)
	match mission.stage:
		1:
			destination = Vector3(-5, 1, 12)
		2:
			destination = Vector3(0, 1, 0)
		3:
			destination = Vector3(0, 1, 19)
	var distance := player.global_position.distance_to(destination)
	objective_label.text = "%s\nДо цели: %.1f м" % [mission.objective, distance]
	if mission.completed:
		target_label.text = "СИГНАЛ ПЕРЕДАН — МИССИЯ ЗАВЕРШЕНА"
		return
	var id: String = player.aimed_id()
	if id.is_empty():
		target_label.text = ""
	elif interiors.devices.has(id):
		target_label.text = "[E] Использовать   [R] Откат — %s" % id.get_file()
	elif structure.nodes.has(id):
		target_label.text = "[F] Разрушить   [R] Откат — %s" % id.get_file()
	else:
		target_label.text = ""
