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
var sections: Array[String] = []

func configure(player_node: Node3D, world_node: Node, section_ids: Array[String]) -> void:
	player = player_node
	world = world_node
	sections = section_ids.duplicate()
	var saved = world.progress.get("stage", 0)
	var resume := clampi(int(saved), 0, 3) if saved is float or saved is int else 0
	completed = resume == 3 and world.progress.get("completed", false) == true
	stage = resume
	_set_stage(resume)
	if completed:
		objective = "ЗАДАНИЕ ВЫПОЛНЕНО · Сигнал из Морозова передан"
	elif resume > 0:
		player.position = checkpoint()
		player.look_at(Vector3(-5, player.position.y, 12) if resume == 1 else Vector3(0, player.position.y, 19 if resume == 3 else 0))

func checkpoint() -> Vector3:
	# Land on clear terrain outside the extraction radius after a restart.
	match stage:
		1: return Vector3(-7, 1, -7)
		2: return Vector3(-7, 1, 12)
		3: return Vector3(-5, 1, 3)
	return Vector3(0, 1, 19)

func _persist() -> void:
	world.progress["stage"] = stage
	world.progress["completed"] = completed
	world.save_world()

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
			for id in sections:
				if bool(world.states[id].get("destroyed", false)):
					_set_stage(3)
					break
		3:
			if player.global_position.distance_to(Vector3(0, 1, 19)) < 4.0:
				completed = true
				_persist()
				objective = "ЗАДАНИЕ ВЫПОЛНЕНО: сигнал из Морозова передан"
				objective_changed.emit(stage, objective)
				mission_completed.emit()

func _set_stage(value: int) -> void:
	if stage != value:
		stage = value
		_persist()
	match stage:
		0:
			objective = "01 / Подойди к подъезду пятиэтажки"
		1:
			objective = "02 / Отключи щит у западного тротуара"
		2:
			objective = "03 / Открой пролом в пятиэтажке"
		3:
			objective = "04 / Вернись к сигнальному маяку"
	objective_changed.emit(stage, objective)

