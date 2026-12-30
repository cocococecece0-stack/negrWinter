extends SceneTree
## Place the player at each approach, then use the real physics controller,
## ray, touch regions and rollback. No completion/progress flags.
var player
var overlay
func _initialize(): call_deferred("run")
func ticks(count:int):
	for i in count: await physics_frame
func tap(key:String):
	overlay.sync()
	assert(overlay.available(key))
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.position=overlay.size*overlay.controller.ACTIONS[key]
		event.pressed=pressed
		event.index=3
		root.push_input(event,true)
	await ticks(22)
func run():
	root.disable_3d=true
	var hz:=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=hz
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(5)
	current_scene.ui.touch.press(KEY_M)
	current_scene.ui.touch.press(KEY_8)
	await ticks(6)
	var demo=current_scene
	player=demo.player
	overlay=demo.get_node("TouchControls").overlay
	var stems=demo.get_node("StreetDressing/FirTrunks")
	assert(stems.get_child_count()==16)
	var space=player.get_world_3d().direct_space_state
	for trunk in stems.get_children():
		var v:Vector3=trunk.global_position
		for sign_x in [-1.,1.]:
			var line:=Vector3(.45*sign_x,0,0)
			var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(v+line,v-line,1))
			assert(hit and hit.collider==stems,str(v))
	var stair:=AABB(Vector3(-2.4,-.17,-6.6),Vector3(4.8,3.,15.4))
	for body in demo.get_node("WinterStreet/ParkedCars").cars:
		var hull:CollisionShape3D=body.get_child(1)
		assert(not stair.intersects(hull.global_transform*AABB(-hull.shape.size*.5,hull.shape.size)))
	var front=demo.districts.find_child("Severny14",true,false)
	assert(front)
	for x in [0.,1.12,-1.12]:
		var q:=PhysicsRayQueryParameters3D.create(front.to_global(Vector3(x,1.,2.6)),front.to_global(Vector3(x,1.,.1)),1)
		var hit=space.intersect_ray(q)
		assert(hit and hit.collider==front.get_parent())
		assert(front.to_local(hit.position).z>(1.69 if x else .34))
	var box=demo.interiors
	player.position=Vector3(-5,1.,14.5)
	player.velocity=Vector3.ZERO
	player.rotation.y=0.
	player.camera.rotation.x=-.12
	await ticks(12)
	assert(player.aimed_id()==box.POWER)
	assert(box.powered and not box.cover_open)
	await tap("LID")
	assert(box.powered and box.cover_open and box.cabinet_door.rotation_degrees.y< -100.)
	await tap("USE")
	assert(not box.powered and box.cover_open)
	await tap("LID")
	assert(not box.cover_open and not box.powered)
	assert(demo.world.rewind_object(box.POWER))
	await ticks(22)
	assert(box.cover_open and not box.powered)
	assert(demo.world.rewind_object(box.POWER))
	await ticks(22)
	assert(box.cover_open and box.powered)
	player.touch_move=Vector2.UP
	await ticks(hz)
	player.touch_move=Vector2.ZERO
	assert(player.position.z>12.55 and player.position.z<13.15)
	assert(player.viewmodel.stow>.4)
	print("NORTH_PASS ",hz," Hz 32 stem casts, 5 bays, porch, 2 rails, lid, switch, 2 undo, hand stow ",player.viewmodel.stow)
	demo.queue_free()
	await ticks(4)
	quit()
