extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const SLOT := "morozov_resume_test"
const PATH := "user://worlds/" + SLOT + "/morozov_north_004.json"
var demo

func _initialize():
	call_deferred("_run")

func clear_slot():
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(PATH + suffix)

func reopen():
	if is_instance_valid(demo):
		demo.free()
	demo = Demo.instantiate()
	demo.save_slot = SLOT
	root.add_child(demo)
	current_scene = demo
	demo.get_node("TouchControls").set_enabled(true)

func _run():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	clear_slot()
	reopen()
	assert(demo.mission.stage == 0)
	demo.get_node("Weather").set_weather(2)
	demo.player.position = Vector3(-2,1,-7)
	demo.mission._process(.016)
	reopen()
	assert(demo.mission.stage == 1 and demo.get_node("Weather").mode == 2)
	assert(demo.interiors.interact(demo.mission.POWER_ID))
	demo.mission._process(.016)
	reopen()
	assert(demo.mission.stage == 2 and not demo.interiors.powered)
	assert(demo.interiors.cabinet_door.rotation_degrees.y< -100.)
	var id: String = demo.structure.sections[0]
	demo.structure.damage_section(id)
	demo.mission._process(.016)
	reopen()
	for i in 5:
		await physics_frame
	assert(demo.mission.stage == 3 and not demo.mission.completed)
	assert(demo.structure.cascades[id].size() == 5)
	assert(demo.player.last_breach == id)
	demo.player.camera.look_at(demo.structure.nodes[id].global_position)
	assert(demo.player.rewind_aimed())
	for member in demo.structure.sections:
		assert(not demo.world.states[member].destroyed)
	reopen()
	assert(demo.mission.stage == 3 and not demo.mission.completed)
	demo.player.position = Vector3(0,1,19)
	demo.mission._process(.016)
	reopen()
	await process_frame
	await process_frame
	assert(demo.mission.completed)
	var hud = demo.get_node("MissionHUD")
	assert(hud.finish.visible and not demo.player.is_physics_processing())
	assert(hud.replay_label.get_global_rect().size.x >= 200)
	assert(root.get_visible_rect().encloses(hud.finish.get_global_rect()))
	assert(not hud.replay_label.get_global_rect().intersects(hud.city_label.get_global_rect()))
	var e := InputEventScreenTouch.new()
	e.index = 2
	e.position = hud.replay_label.get_global_rect().get_center()
	e.pressed = true
	demo.get_node("TouchControls").handle_touch(e)
	await process_frame
	await process_frame
	demo = current_scene
	assert(demo.replay and demo.world.transient and demo.mission.stage == 0)
	var before := FileAccess.get_file_as_string(PATH)
	demo.structure.damage_section(id)
	assert(FileAccess.get_file_as_string(PATH) == before)
	reopen()
	assert(demo.mission.completed and not demo.world.states[id].destroyed)
	clear_slot()
	print("PASS: resume every objective, weather, cascade undo, extraction, isolated replay")
	quit(0)
