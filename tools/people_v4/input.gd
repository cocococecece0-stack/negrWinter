extends SceneTree
## Actual touch handler, gameplay camera, movement and contact signal.
var touch
var player
var size: Vector2
var fails := 0

func _initialize(): call_deferred("_run")

func check(condition: bool, label: String):
	if condition: return
	fails+=1
	push_error(label)

func finger(i: int, pos: Vector2, pressed := true):
	var ev := InputEventScreenTouch.new()
	ev.index=i
	ev.position=pos
	ev.pressed=pressed
	check(touch.handle_touch(ev),"unhandled touch "+str(i))

func _run():
	var hz := 30 if OS.get_cmdline_user_args().has("--hz30") else 60
	Engine.physics_ticks_per_second=hz
	print("Physics Hz ",hz)
	root.disable_3d=true
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	player=demo.player
	touch=demo.get_node("TouchControls")
	touch.set_enabled(true)
	size=root.get_visible_rect().size
	check(demo.districts.travel(0),"travel")
	player.position=Vector3(6.,1.,12.)
	player.rotation=Vector3.ZERO
	for k in 26: await physics_frame
	var aim: Transform3D=player.ray.transform
	var hands=player.viewmodel
	var layer=demo.get_node("Climate").contact
	var hits: int=layer.impacts
	var pulses: int=hands.response.pulses
	finger(0,touch.stick_center(size)+Vector2.UP*touch.stick_radius(size))
	finger(1,Vector2(.55,.42)*size)
	finger(2,touch.ACTIONS.RUN*size)
	finger(3,touch.ACTIONS.USE*size)
	var drag:=InputEventScreenDrag.new()
	drag.index=1
	drag.relative=Vector2(19,1)
	touch.handle_touch(drag)
	check(absf(player.rotation.y)>.001 and player.touch_sprint and player.touch_move.y<-.98,"stick look run")
	for k in int(.6*hz): await physics_frame
	check(layer.impacts-hits>=3 and layer.impacts-hits==hands.response.pulses-pulses,"step contact adapter")
	finger(4,touch.ACTIONS.JUMP*size)
	finger(5,touch.ACTIONS.VIEW*size)
	check(touch.touches.size()==6 and player.touch_jump,"six held fingers")
	finger(5,touch.ACTIONS.VIEW*size,false)
	for k in ceili(.133*hz): await physics_frame
	check(player.shoulder.enabled and player.velocity.y>0. and player.shoulder.view.current,"jump and shoulder")
	demo.transit.toggle()
	check(touch.touches.is_empty() and player.touch_move==Vector2.ZERO and not player.touch_sprint and not player.touch_jump,"stale atlas input")
	demo.transit.toggle()
	finger(2,touch.ACTIONS.RUN*size)
	touch._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not player.touch_sprint and touch.touches.is_empty(),"stale resume input")
	var peak := 0.
	for k in hz:
		await physics_frame
		peak=maxf(peak,absf(player.camera.v_offset))
	check(peak>.001 and peak<=.016,"landing offset")
	check(player.ray.transform==aim and player.ray.get_parent()==player.camera,"aim ownership")
	print("Touch contacts ",layer.impacts-hits," pulses ",hands.response.pulses-pulses," surface ",hands.response.last_surface," vertical peak mm ",1000.*peak)
	player.toggle_view()
	player.rotation=Vector3.ZERO
	player.camera.rotation=Vector3.ZERO
	var slab:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(2.4,2.,.04)
	slab.add_child(shape)
	demo.add_child(slab)
	slab.global_position=player.camera.global_position+Vector3.FORWARD*.46
	for k in 3: await physics_frame
	check(hands.response.close.x>.72 and hands.response.close.y>.72,"wrists not braced")
	hands.play_action("interact")
	var depth:=0.
	for k in int(.6*hz):
		await physics_frame
		for arm in hands.arms:
			var mesh: Mesh=arm.get_child(0).mesh
			var glove: PackedVector3Array=mesh.surface_get_arrays(mesh.get_surface_count()-1)[Mesh.ARRAY_VERTEX]
			for point in glove:
				depth=maxf(depth,-(arm.transform*point).z)
	print("Wrist test depth ",depth," wall 0.44")
	check(depth<.44,"hand through wall")
	slab.queue_free()
	for k in 18: await physics_frame
	check(hands.response.close.is_zero_approx(),"brace release")
	print("Input failures ",fails)
	quit(int(fails>0))
