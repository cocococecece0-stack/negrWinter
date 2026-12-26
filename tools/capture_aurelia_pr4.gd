extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const HUB := Vector3(8000,0,0)
const OUTPUT := "/tmp/aurelia-pr4"
const FRAMES := 120
var demo
var chapter
var take := "crossing-sunset"
func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")

func _pose(pos: Vector3, target: Vector3):
	demo.player.position=HUB+pos
	demo.districts.stream(demo.player.position)
	demo.player.camera.look_at(HUB+target)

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
	var wet := take=="crossing-rain"
	var center := Vector3(400,0,400) if wet else Vector3.ZERO
	if wet: chapter.visit(3)
	chapter.lighting(wet,false)
	chapter.set_rain(wet,false)
	_pose(center+Vector3(8.6,1,28),center+Vector3(0,3.4,0))
	# Choose a time of day/traffic cycle for the tour. Actors evolve normally.
	chapter.clock=35. if wet else 9.
	for k in 30:
		await process_frame
		await RenderingServer.frame_post_draw
	for frame in FRAMES:
		var t := float(frame)/float(FRAMES-1)
		_pose(center+Vector3(8.6,1,lerpf(28.,17.,smoothstep(0.,1.,t))),center+Vector3(0,3.4,-5.))
		await process_frame
		await RenderingServer.frame_post_draw
		if frame%15==0:
			print("CROSSING ",frame," phase=",chapter.flow.phase(chapter.clock,true)," visible=",chapter.traffic.is_visible_in_tree())
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%frame)!=OK:
			quit(1)
			return
	print("AURELIA PR4 CAPTURE PASS ",take)
	quit(0)
