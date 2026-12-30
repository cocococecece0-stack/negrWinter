extends "res://native/tests/test_morozov_districts.gd"
## Hold a genuine stick press from the first input frame after choosing a
## district. No drag events can reacquire it after an unintended reset.
func _run():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	var touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	await process_frame
	await process_frame
	tap(demo.get_node("MissionHUD").explore_label.get_global_rect().get_center())
	var city = demo.districts
	var p = demo.player
	for district in [0,1]:
		await process_frame
		await process_frame
		assert(demo.transit.opened)
		tap(demo.transit.entries[district].get_global_rect().get_center())
		assert(city.active and not demo.transit.opened and city.district==district)
		var origin: Vector3 = p.position
		var screen := root.get_visible_rect().size
		var hold := InputEventScreenTouch.new()
		hold.index = 6
		hold.position = touch.stick_center(screen)+Vector2.UP*touch.stick_radius(screen)
		hold.pressed = true
		assert(touch.handle_touch(hold))
		for tick in 330:
			await physics_frame
			assert(touch.stick_index==6 and p.touch_move.y<-.98)
			if city.seconds>0: break
		assert(city.seconds>0 and city.signals==(2<<district)-1)
		assert(p.is_on_floor() and p.position.distance_to(city.relay(district))<2.)
		print("ARRIVAL ",district," ",origin," -> ",p.position," relay ",city.relay(district))
		hold.pressed = false
		assert(touch.handle_touch(hold))
		assert(touch.stick_index==-1 and p.touch_move==Vector2.ZERO)
		if district==0: tap(screen*touch.ACTIONS["SKY"])
	demo.queue_free()
	# Fixed simulation steps finish before the audio mixer consumes stop.
	await process_frame
	OS.delay_msec(125)
	for i in 4: await process_frame
	print("PASS: first stick survives two district changes and releases at both relays")
	quit()
