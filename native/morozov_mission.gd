extends Node
## First playable objective loop: enter, cut power, break support, escape.
## This is a vertical-slice mission, not the final eight-chapter campaign.
signal objective_changed(stage: int, objective: String)
signal mission_completed()
const POWER_ID := "morozov/north/demo/power/main"
var stage := 0
var completed := false
var player: Node3D
var world: Node
var objective := ""
var initial_destroyed: Dictionary = {}

func configure(player_node: Node3D, world_node: Node, section_ids: Array[String]) -> void:
	player = player_node
	world = world_node
	for id in section_ids:
		initial_destroyed[id] = bool(world.states[id].get("destroyed", false))
	_set_stage(0)

func _process(_delta: float) -> void:
	if completed or not is_instance_valid(player) or world == null:
		return
	match stage:
		0:
			if player.global_position.distance_to(Vector3(0, 1, -7)) < 5.0:
				_set_stage(1)
		1:
			if world.states.has(POWER_ID) and not bool(world.states[POWER_ID].get("active", true)):
				_set_stage(2)
		2:
			for id in initial_destroyed:
				if not initial_destroyed[id] and bool(world.states[id].get("destroyed", false)):
					_set_stage(3)
					break
		3:
			if player.global_position.distance_to(Vector3(0, 1, 19)) < 4.0:
				completed = true
				objective = "ЗАДАНИЕ ВЫПОЛНЕНО: сигнал из Морозова передан"
				objective_changed.emit(stage, objective)
				mission_completed.emit()

func _set_stage(value: int) -> void:
	stage = value
	match stage:
		0:
			objective = "01 / Подойди к подъезду пятиэтажки"
		1:
			objective = "02 / Найди и отключи электрощит (-5, 1, 12)"
		2:
			objective = "03 / Разруши одну уцелевшую секцию здания (F)"
		3:
			objective = "04 / Вернись к точке эвакуации (0, 1, 19)"
	objective_changed.emit(stage, objective)
