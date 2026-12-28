extends SceneTree
func _initialize(): call_deferred("_test")

func _test():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	var player = demo.player
	var touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	var size := root.get_visible_rect().size
	for pressed in [true,false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 2
		tap.position = size*touch.ACTIONS.VIEW
		tap.pressed = pressed
		touch.handle_touch(tap)
	assert(player.shoulder.enabled)
	for i in 30: await physics_frame
	var view = player.shoulder.view
	assert(view.current and not player.viewmodel.visible)
	var pos: Vector3 = player.camera.global_position
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3.,3.,.14)
	wall.add_child(shape)
	demo.add_child(wall)
	wall.global_position = pos+player.camera.global_basis.z*.62
	for i in 4: await physics_frame
	assert(player.camera.current and player.viewmodel.visible and not player.shoulder.visible)
	assert(player.ray.get_parent()==player.camera)
	wall.queue_free()
	for i in 32: await physics_frame
	assert(view.current and player.shoulder.actor.rig.get_bone_count()==13)
	var command := InputEventKey.new()
	command.keycode = KEY_X
	command.pressed = true
	player._unhandled_input(command)
	assert(player.camera.current and player.viewmodel.visible)
	print("PASS: shoulder tap, wall collapse, recovery, ray ownership, return to eyes")
	quit()
