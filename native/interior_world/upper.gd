extends Node3D
## Visual lease only. The belfry keeps ownership of the mechanisms and inputs.
var area := 3
var counter := false
var far := false
var contact: Callable
var stock := preload("stockroom.gd").new()
func build(data: Dictionary, persistence, distant: bool):
	global_transform=data.pose
	far=distant
	add_child(stock)
	stock.install(data,persistence,far)
func set_distance(value: bool):
	far=value
	stock.rebuild(far)
func animate(_dt: float,_supplied: bool,_nearby: bool):
	stock.lamp.visible=not far
func aim(_player) -> int:
	return -1
