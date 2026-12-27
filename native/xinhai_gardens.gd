extends Node
## The north yard survives streaming. Reuse its meshes on the next train ride,
## but mount geometry on the actual cell so it follows visibility and teardown.
const Roof = preload("res://native/xinhai_garden_roofs.gd")
const CELL := Vector2i(120,-3)
var city
var current := 0
var tower: ArrayMesh

func _process(_dt: float):
	var cell = city.tiles.get(CELL)
	if not cell: return
	if current!=cell.get_instance_id():
		current = cell.get_instance_id()
		if not tower: tower = Roof.new().pagoda()
		cell.get_node("CloudPagoda").mesh = tower
