extends SceneTree
## Exercise original gameplay controls and actual layout, without reading pixels.
func _initialize():
	call_deferred("_run")

func _run():
	root.disable_3d = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(8))
	var map = demo.transit
	var touch = demo.get_node("TouchControls")
	var hud = demo.get_node("MissionHUD")
	hud.explore()
	var initial := Input.mouse_mode
	if not touch.enabled:
		map.toggle()
		assert(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
		map.toggle()
		assert(initial==Input.mouse_mode)
		touch.set_enabled(true)
	for size in [Vector2i(1280,720),Vector2i(1559,720),Vector2i(1280,960),Vector2i(1728,720)]:
		root.content_scale_size = size
		for tick in 3: await process_frame
		var screen := root.get_visible_rect().size
		assert(screen.is_equal_approx(Vector2(size)))
		var inset: Vector2 = hud.safe_origin(screen,Vector2i(2436,1125),Rect2i(132,0,2172,1062))
		if OS.get_cmdline_user_args().has("--touch"):
			assert(hud.panel.position.x >= inset.x-.01)
		var e := InputEventScreenTouch.new()
		e.position = screen*touch.ACTIONS.SKY
		e.pressed = true
		touch.handle_touch(e)
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(0,116)
		drag.position = e.position+drag.relative
		touch.handle_touch(drag)
		e.pressed = false
		touch.handle_touch(e)
		assert(not map.opened and touch.look_index==-1)
		for down in [true,false]:
			e.pressed = down
			touch.handle_touch(e)
		for tick in 3: await process_frame
		assert(map.opened and not demo.player.is_physics_processing())
		var rect: Rect2 = map.panel.get_global_rect()
		assert(root.get_visible_rect().encloses(rect))
		var used := []
		for label in map.entries+map.local_stops+[map.resume]:
			var box: Rect2 = label.get_global_rect()
			assert(label.is_visible_in_tree() and rect.encloses(box))
			for other in used: assert(not box.intersects(other))
			used.append(box)
		var wheel := InputEventMouseButton.new()
		wheel.pressed = true
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.position = map.entries[0].get_global_rect().get_center()
		map._input(wheel)
		assert(map.opened and city.aurelia)
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		map._input(escape)
		assert(not map.opened and demo.player.is_physics_processing())
	print("PASS: four layouts, safe HUD, swipe rejection, explicit selection and escape")
	quit()
