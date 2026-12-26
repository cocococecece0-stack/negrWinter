extends SceneTree
## Independent capture-only checks of stage-two features.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const HUB := Vector3(8000,0,0)
const OUTPUT := "/tmp/aurelia-stage2"
const FRAMES := 120
var take := "visitor"
var demo
var chapter
var room
var origin: Vector3
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")

func _pose(p: Vector3,target: Vector3, low := false):
	demo.player.position=p
	demo.districts.stream(p)
	if low:
		demo.player.camera.global_position=p+Vector3(0,-.35,0)
	demo.player.camera.look_at(target)

func _run():
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	demo=Demo.instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	await process_frame
	demo.districts.signals=255
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(8)
	demo.player.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	chapter=demo.districts.chapter
	if not is_instance_valid(chapter):
		quit(3)
		return
	if take=="visitor":
		chapter.visit(1)
		chapter.lighting(true,false)
		chapter.set_rain(true,false)
		room=chapter.nearby_venue()
		if not is_instance_valid(room):
			quit(3)
			return
		origin=room.global_position
		# Stand outside sensor radius so only the actual NPC triggers the door.
		_pose(origin+Vector3(3.6,1,room.front-5.5),origin+Vector3(-.4,1.4,room.front+.5))
		for k in 16:
			await process_frame
			await RenderingServer.frame_post_draw
		# Reproducible start mark two metres before the door, as in the regression test.
		chapter.flow.state[11]=Vector4(2.+(room.front+16.8-2.)/12.,0.,0.,0.)
	elif take=="headlights":
		chapter.lighting(true,false)
		chapter.set_rain(true,false)
		_pose(HUB+Vector3(8.8,1,26),HUB+Vector3(0,2.0,-2))
		chapter.clock=12.
		chapter.flow.state[0]=Vector4(33.,4.,0.,0.)
	else:
		chapter.lighting(false,false)
		chapter.set_rain(true,false)
		_pose(HUB+Vector3(1.8,1,24),HUB+Vector3(0,-.07,18),true)
		for k in 22:
			await process_frame
			await RenderingServer.frame_post_draw
	var crossed := false
	for frame in FRAMES:
		var t := float(frame)/float(FRAMES-1)
		if take=="visitor":
			_pose(origin+Vector3(3.6,1,room.front-5.5),origin+Vector3(-.5,1.4,room.front+lerpf(.5,4.,t)))
			var local: Vector3=room.to_local(chapter.actors[11].global_position)
			if local.z>room.front and absf(local.x)<2.:
				crossed=true
			if frame%15==0:
				print("VISITOR ",frame," local=",local," door=",room.aperture," sensor=",room.visitor_near)
		elif take=="headlights":
			_pose(HUB+Vector3(8.8,1,lerpf(26.,20.,t)),HUB+Vector3(0,1.4,-4))
			if frame%15==0:
				var beams := 0
				for lamp in chapter.beams.values(): beams+=int(lamp.visible)
				print("HEADLIGHTS ",frame," active=",beams)
		else:
			_pose(HUB+Vector3(1.8,1,lerpf(24.,22.,t)),HUB+Vector3(0,-.07,17.3),true)
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%frame)!=OK:
			quit(1)
			return
	if take=="visitor" and not crossed:
		push_error("Visitor did not cross actual venue threshold")
		quit(4)
		return
	print("AURELIA STAGE2 CAPTURE PASS ",take," visitor_crossed=",crossed)
	quit(0)
