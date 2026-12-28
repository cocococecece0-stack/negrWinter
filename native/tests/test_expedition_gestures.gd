extends SceneTree
## Exercise the real expedition capsule and independent touch owners.
class Expedition extends Node3D:
	var transit
	var mission
	var districts = {"active": false}

func _initialize():
	call_deferred("_run")

func finger(touch, id: int, pos: Vector2, down: bool, cancel := false):
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = down
	e.canceled = cancel
	touch.handle_touch(e)

func _run():
	var scene := Expedition.new()
	root.add_child(scene)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40,1,40)
	floor_body.add_child(shape)
	floor_body.position.y = -.5
	scene.add_child(floor_body)
	var player = preload("res://native/morozov_player.gd").new()
	player.position.y = .92
	scene.add_child(player)
	var touch = preload("res://native/morozov_touch_controls.gd").new()
	scene.add_child(touch)
	touch.configure(player,true)
	for tick in 10: await physics_frame
	assert(player.is_on_floor())
	var size := root.get_visible_rect().size
	finger(touch,0,touch.stick_center(size)+Vector2.UP*touch.stick_radius(size),true)
	finger(touch,1,size*.5,true)
	finger(touch,2,size*touch.ACTIONS.RUN,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.relative = Vector2(17,-5)
	drag.position = size*touch.ACTIONS.SKY
	touch.handle_touch(drag)
	assert(player.rotation.y<0 and touch.look_index==1 and player.touch_sprint)
	var jump: Vector2 = size*touch.ACTIONS.JUMP
	finger(touch,3,jump,true)
	finger(touch,3,jump,false)
	await physics_frame
	print("quick tap velocity ",player.velocity)
	var jumped: bool = player.velocity.y > 4. and player.velocity.length()>8.
	finger(touch,1,size*.5,false,true)
	assert(touch.look_index==-1 and player.touch_sprint and player.touch_move.y<-.95)
	touch.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	print("pause owners ",touch.touches)
	var released: bool = touch.touches.is_empty() and not player.touch_sprint and player.touch_move==Vector2.ZERO
	touch.reset_touches()
	for tick in 42: await physics_frame
	finger(touch,3,jump,true)
	for tick in 45: await physics_frame
	finger(touch,3,jump,false)
	finger(touch,4,jump,true)
	finger(touch,4,jump,false,true)
	await physics_frame
	assert(jumped and released and player.is_on_floor())
	print("PASS: short jump, held landing, pause and independent move/look/sprint")
	quit()
