extends SceneTree

func _initialize(): call_deferred("_run")

func find_button(pad, key: int) -> Vector2:
	for b in pad.buttons:
		if b[1]==key:
			var box: Rect2 = b[0]
			for other in pad.buttons:
				if other[1]!=key: assert(not box.intersects(other[0]))
			return box.get_center()
	assert(false)
	return Vector2.ZERO

func _run():
	assert(not FileAccess.file_exists("user://tide.cfg"))
	root.size = Vector2i(1280,720)
	var game = load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.toggle("")
	var pad = game.ui.touch
	var car = game.car
	game.hero.position = car.position+Vector3.LEFT*2.35
	game.command(KEY_E)
	for i in 70: game.move(1./60.)
	for flip in [true,false]:
		pad.O.values.left=int(flip)
		pad.stick_on_right = flip
		for scale in 3:
			car.velocity = 0.
			pad.O.values.button_scale = [90,100,110][scale]
			pad.refresh()
			find_button(pad,KEY_L)
			find_button(pad,pad.GEAR)
			var distance: float = car.head[0].spot_range
			pad.press(KEY_L)
			assert(car.high_beam and car.head[0].spot_range>distance)
			for light in car.head: assert(not light.shadow_enabled)
			pad.press(KEY_L)
			assert(not car.high_beam and car.head[0].spot_range==distance)
			pad.simulate(1,find_button(pad,KEY_LEFT),true)
			pad.simulate(2,find_button(pad,pad.GAS),true)
			pad.simulate(3,find_button(pad,KEY_X),true)
			car.velocity = 4.
			game.move(1./60.)
			assert(car.steering>0. and car.handbrake and car.velocity<4. and pad.pad.y<0.)
			pad.simulate(3,Vector2.ZERO,false)
			game.move(1./60.)
			assert(not car.handbrake and pad.pad.y<0.)
			pad.simulate(3,find_button(pad,KEY_X),true)
			pad.reset()
			game.move(1./60.)
			assert(not car.handbrake and pad.pad.is_zero_approx())
	print("PASS six layouts, steering + power + rear brake, cancel, twin beam modes")
	game.free()
	for i in 5: await process_frame
	OS.delay_msec(130)
	quit()
