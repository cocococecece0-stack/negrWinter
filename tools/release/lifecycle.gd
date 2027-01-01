extends SceneTree
const Glass = preload("res://native/mobile/skin.gd")
func _initialize():
	Engine.physics_ticks_per_second = 30 if OS.get_cmdline_user_args().has("--hz30") else 60
	call_deferred("run")

func point(pad, key: int) -> Vector2:
	for b in pad.buttons:
		if b[1]==key: return b[0].get_center()
	assert(false, "missing control")
	return Vector2.ZERO

func run():
	seed(9901)
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	root.disable_3d = true
	# Dummy display ignores --resolution. Match the project canvas at 2436x1125.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	for dims: Vector2i in [Vector2i(2436,1125),Vector2i(2796,1290),Vector2i(2388,1668),Vector2i(1920,1080)]:
		for left in [0,132]:
			var area := Glass.safe(Vector2(dims), dims, Rect2i(left,0,dims.x-132,dims.y-50))
			assert(area.position.x>=left and area.end.x<=dims.x-(132-left) and area.end.y<=dims.y-50)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 4: await process_frame
	var game = current_scene
	var pad = game.ui.touch
	assert(pad.size.is_equal_approx(Vector2(1559,720)))
	game.travel(0)
	pad.update_state()
	pad.press(KEY_E)
	for i in 142: await physics_frame
	assert(game.car.occupied and pad.driving)
	# Three IDs. Cancelling one must leave both of the other holds intact.
	pad.simulate(0,point(pad,pad.GAS),true)
	pad.simulate(1,point(pad,KEY_LEFT),true)
	pad.simulate(2,point(pad,KEY_SPACE),true)
	for frame in 3: await physics_frame
	var cancel := InputEventScreenTouch.new()
	cancel.index = 2
	cancel.canceled = true
	cancel.position = point(pad,KEY_SPACE)
	game._input(cancel)
	assert(not pad.held(KEY_SPACE) and pad.pad==Vector2(-1,-1))
	pad.simulate(2,point(pad,KEY_SPACE),true)
	assert(pad.held(KEY_SPACE) and pad.held(pad.GAS))
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert(paused and game.ui.menu=="hub" and game.ui.hub.visible and game.ui.hub.page=="pause" and pad.hands.is_empty() and pad.pad==Vector2.ZERO)
	game.command(KEY_ESCAPE)
	pad.update_state()
	assert(not pad.held(KEY_SPACE) and not pad.held(pad.GAS))
	print("INPUT_HZ ",Engine.physics_ticks_per_second," layout=",pad.size," reused=2")
	var old_view: bool = game.car.cockpit
	for id in [0,1,2,3,4,5]:
		var pos := point(pad,[pad.GAS,KEY_LEFT,KEY_SPACE,KEY_C,KEY_RIGHT][id]) if id<5 else Vector2(pad.size)*.5
		pad.simulate(id,pos,true)
		assert(pad.hands.size()==id+1)
	# Driving view is a tap. Six holds must coexist until a valid release.
	assert(pad.held(KEY_SPACE) and pad.held(pad.GAS) and game.car.cockpit==old_view and pad.taps.has(3))
	pad.simulate(3,point(pad,KEY_C),false)
	assert(game.car.cockpit!=old_view and not pad.taps.has(3) and pad.hands.size()==5)
	pad.simulate(3,point(pad,KEY_C),true)
	pad.simulate(4,Vector2.ZERO,false)
	assert(pad.pad.x<-.9 and pad.pad.y<-.9)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(paused and game.ui.menu=="hub" and game.ui.hub.visible and game.ui.hub.page=="pause" and pad.hands.is_empty() and pad.pad==Vector2.ZERO)
	var at: Vector3 = game.car.position
	for id in [4,0,2,1,5,3]: pad.simulate(id,Vector2.ZERO,false)
	for tick in 5: await physics_frame
	assert(game.car.cockpit!=old_view and pad.taps.is_empty())
	assert(at==game.car.position and FileAccess.file_exists("user://tide.cfg"))
	game.command(KEY_ESCAPE)
	assert(not game.ui.hub.visible)
	pad.simulate(0,point(pad,KEY_RIGHT),true)
	assert(pad.pad.x>.99)
	await physics_frame
	assert(not paused and pad.pad.x>.99)
	pad.simulate(0,Vector2.ZERO,false)
	# A second press during a door animation cannot reverse ownership.
	for occupied in [false,true]:
		pad.update_state()
		pad.press(KEY_E)
		game.command(KEY_E)
		assert(game.car.swinging and game.car.occupied==occupied)
		for tick in 142: await physics_frame
		pad.update_state()
		assert(not game.car.swinging and pad.driving==occupied)
		assert(pad.hands.is_empty() and pad.pad==Vector2.ZERO)
	game.command(KEY_M)
	game.command(KEY_8)
	for i in 6: await process_frame
	var demo = current_scene
	var field = demo.get_node("TouchControls")
	assert(not paused)
	demo.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(paused and field.overlay.sheet=="PAUSE" and demo.world.save_failed==false)
	field.overlay.open("BAG")
	demo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(paused and field.overlay.hub.visible and field.overlay.hub.page=="items")
	assert(field.overlay.hub.surface and field.overlay.atlas==null)
	field.overlay.hub.close()
	assert(paused and field.overlay.sheet=="PAUSE")
	field.overlay.close()
	assert(not paused and demo.player.touch_move.is_zero_approx())
	demo.queue_free()
	for tick in 10: await process_frame
	print("PASS six fingers, split pedals, camera, cancellation, ID reuse, two suspend paths, bag ownership")
	quit()
