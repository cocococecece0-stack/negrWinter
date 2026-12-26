extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const PATH := "user://worlds/district_test/morozov_north_004.json"
var demo

func _initialize():
	call_deferred("_run")

func clean():
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(PATH+suffix)

func tap(p: Vector2):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 2
		e.position = p
		e.pressed = down
		demo.get_node("TouchControls").handle_touch(e)

func _run():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	clean()
	demo = Demo.instantiate()
	demo.save_slot = "district_test"
	root.add_child(demo)
	var city = demo.districts
	var map = demo.transit
	var touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	assert(not city.travel(8))
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	await process_frame
	await process_frame
	tap(demo.get_node("MissionHUD").explore_label.get_global_rect().get_center())
	for i in 9:
		await process_frame
		await process_frame
		assert(map.opened and root.get_visible_rect().encloses(map.panel.get_global_rect()))
		if i == 0:
			tap(map.entries[8].get_global_rect().get_center())
			assert(map.opened and not city.aurelia)
		tap(map.entries[i].get_global_rect().get_center())
		assert(not map.opened and city.active)
		assert(city.region(demo.player.position) == i)
		assert(city.tiles.size() == 25)
		assert(demo.player.is_physics_processing())
		demo.player.touch_move = Vector2(0,-1)
		for tick in 330:
			await physics_frame
			if city.seconds > 0: break
		demo.player.touch_move = Vector2.ZERO
		assert(demo.player.is_on_floor())
		assert(city.seconds > 0)
		if i < 8:
			assert(city.signals == (1<<(i+1))-1)
			tap(root.get_visible_rect().size * touch.ACTIONS["SKY"])
		else:
			assert(city.aurelia and city.found_aurelia)
			assert(not demo.get_node("Snowfall").visible)
	assert(city.travel(1))
	assert(demo.get_node("Snowfall").visible)
	demo.player.rotation = Vector3.ZERO
	demo.player.touch_move = Vector2(0,1)
	for tick in 152:
		await physics_frame
	assert(city.center == Vector2i(-20,1))
	assert(city.tiles.size() == 25 and demo.player.is_on_floor())
	demo.free()
	demo = Demo.instantiate()
	demo.save_slot = "district_test"
	root.add_child(demo)
	assert(demo.districts.signals == 255)
	assert(demo.districts.travel(8))
	clean()
	print("PASS: eight districts, touch map, streaming seam, relays, saved unlock and Aurelia return")
	quit(0)
