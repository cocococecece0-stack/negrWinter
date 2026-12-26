extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
var demo
var player
var touch

func _initialize():
	call_deferred("_run")

func finger(index: int, pos: Vector2, down: bool):
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = pos
	touch.handle_touch(e)

func tap(key: String):
	var pos: Vector2 = root.get_visible_rect().size * touch.ACTIONS[key]
	finger(2, pos, true)
	finger(2, pos, false)

func walk(x: float, z: float):
	var screen := root.get_visible_rect().size
	var center: Vector2 = touch.stick_center(screen)
	finger(0, center, true)
	for tick in 420:
		var offset: Vector3 = Vector3(x, player.position.y, z) - player.position
		if offset.length() < .16:
			break
		var local: Vector3 = player.global_basis.inverse() * offset.normalized()
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = center + Vector2(local.x,local.z) * touch.stick_radius(screen)
		touch.handle_touch(drag)
		await physics_frame
	finger(0, center, false)
	await physics_frame
	print("Waypoint ", player.position)
	assert(Vector2(player.position.x-x, player.position.z-z).length() < .3)

func aim(point: Vector3):
	var offset: Vector3 = point - player.camera.global_position
	player.rotation.y = atan2(-offset.x,-offset.z)
	player.camera.rotation.x = asin(offset.normalized().y)
	await physics_frame

func _run():
	demo = Demo.instantiate()
	demo.save_slot = "route_test"
	var path := "user://worlds/route_test/morozov_north_004.json"
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)
	root.add_child(demo)
	player = demo.player
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	for name in ["Flat_01","Flat_02","Shop","Workshop"]:
		var furniture = demo.interiors.get_node(name + "/Fittings")
		assert(furniture.mesh.get_surface_count() == 1)
	var door_id := "morozov/north/demo/workshop/door"
	var door = demo.interiors.door_colliders[door_id]
	assert(demo.interiors.interact(door_id))
	assert(door.visible and door.position.x > 1.4)
	assert(demo.interiors.interact(door_id))
	assert(door.position == Vector3.ZERO)
	tap("SKY")
	assert(demo.get_node("Weather").mode == 1)
	await walk(-7,19)
	await walk(-7,-7)
	await walk(-2,-7)
	await process_frame
	assert(demo.mission.stage == 1)
	await walk(-7,-7)
	await walk(-7,12)
	await aim(Vector3(-5,1.2,12))
	tap("USE")
	await process_frame
	await process_frame
	assert(demo.mission.stage == 2)
	await walk(-7,3)
	await walk(-4.95,3)
	await aim(Vector3(-5.1,1.4,1))
	demo.structure.debris_lifetime = 2.2
	tap("BREAK")
	await process_frame
	await process_frame
	assert(demo.mission.stage == 3)
	assert(demo.structure.bodies.size() == 30)
	for tick in 114:
		await physics_frame
	var upper = demo.structure.effects[demo.structure.sections[12]]
	assert(upper.fragments.size() == 12)
	for fragment in upper.fragments:
		assert(fragment.global_position.y < .3)
	tap("REWIND")
	assert(demo.structure.bodies.is_empty())
	for id in demo.structure.sections:
		assert(not demo.world.states[id].destroyed)
	await walk(-7,3)
	await walk(-7,19)
	await walk(-3.8,19)
	await process_frame
	assert(demo.mission.completed)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)
	print("PASS: full route on foot, touch actions, cascade recovery and extraction")
	quit(0)
