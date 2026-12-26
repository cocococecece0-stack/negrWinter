extends SceneTree
## Camera-only verification of the existing four venue interactions.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/aurelia-pr6"
const FRAMES := 120
var demo
var chapter
var take := "reading"
const TAKES := ["reading","cafe","garden","weather"]

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take=arg.trim_prefix("--take=")
	call_deferred("_run")

func _pose(pos: Vector3,target: Vector3):
	demo.player.position=pos
	demo.districts.stream(demo.player.position)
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
	var index: int = TAKES.find(take)
	if not is_instance_valid(chapter) or index<0:
		quit(3)
		return
	chapter.visit(index)
	chapter.lighting(index==1 or index==3,false)
	chapter.set_rain(false,false)
	var room=chapter.nearby_venue()
	if not is_instance_valid(room) or room.district != index:
		push_error("Missing district venue")
		quit(3)
		return
	var origin: Vector3 = room.global_position
	var front: float=room.front
	_pose(origin+Vector3(0,1,front-8),origin+Vector3(0,2.4,2.5))
	for k in 22:
		await process_frame
		await RenderingServer.frame_post_draw
	for frame in FRAMES:
		var z: float
		if frame<60:
			z=lerpf(front-8,front+1.4,smoothstep(0.,1.,float(frame)/59.))
		else:
			z=lerpf(front+1.4,1.0,smoothstep(0.,1.,float(frame-60)/24.))
		_pose(origin+Vector3(0,1,z),origin+Vector3(0,2.0,2.8))
		if frame==52:
			print("VENUE DOOR APERTURE ",room.aperture)
		if frame==85:
			var before: int=room.mode
			if room.control(demo.player.global_position)!=1:
				push_error("Console is not in reach")
				quit(4)
				return
			if not chapter.use(false):
				push_error("Venue interaction failed")
				quit(4)
				return
			if room.mode==before:
				push_error("Venue did not change")
				quit(4)
				return
			print("VENUE INTERACTION ",take," ",before," -> ",room.mode)
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/%04d.png"%frame)!=OK:
			quit(1)
			return
	print("AURELIA PR6 CAPTURE PASS ",take)
	quit(0)
