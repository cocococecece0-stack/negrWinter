extends SceneTree
## Capture-only tour of the unmodified Aurelia game.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/aurelia-pr2"
const HUB := Vector3(8000,0,0)
const FRAMES := 90
var demo
var chapter
var take := "street"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take = arg.trim_prefix("--take=")
	call_deferred("_run")

func _pose(pos: Vector3, target: Vector3) -> void:
	demo.player.position = HUB+pos
	demo.districts.stream(demo.player.position)
	demo.player.camera.look_at(HUB+target)

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	await process_frame
	demo.districts.signals = 255
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(8)
	demo.player.set_physics_process(false)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	chapter = demo.districts.chapter
	if not is_instance_valid(chapter):
		push_error("Expected Aurelia chapter")
		quit(2)
		return
	if take == "gallery":
		chapter.visit(1)
		chapter.lighting(true,false)
		chapter.set_rain(true,false)
		_pose(Vector3(429,1,11),Vector3(429,2.6,31.4))
	elif take == "rain-night":
		chapter.visit(3)
		chapter.lighting(true,false)
		chapter.set_rain(true,false)
		_pose(Vector3(408.7,1,377),Vector3(400,4,440))
	else:
		chapter.lighting(false,false)
		chapter.set_rain(false,false)
		_pose(Vector3(8.7,1,-41),Vector3(0,5,18))
	for k in range(28):
		await process_frame
		await RenderingServer.frame_post_draw
	for frame in FRAMES:
		var t := float(frame)/float(FRAMES-1)
		if take == "gallery":
			var z := lerpf(11.,29.,smoothstep(0.,.78,t))
			_pose(Vector3(429,1,z),Vector3(429,1.9,31.4))
			if frame==76:
				var gallery = chapter.nearby_gallery()
				if not gallery:
					push_error("Gallery interaction out of reach")
					quit(3)
					return
				var former: int = gallery.exhibit
				chapter.use(false)
				if gallery.exhibit == former:
					push_error("Gallery did not change")
					quit(3)
					return
				print("AURELIA GALLERY EXHIBIT CHANGED ",former," -> ",gallery.exhibit)
		elif take == "rain-night":
			_pose(Vector3(408.7,1,lerpf(377.,408.,t)),Vector3(400,lerpf(4.,8.,t),450))
		else:
			_pose(Vector3(8.7,1,lerpf(-41.,-8.,t)),Vector3(0,lerpf(5.,9.,t),38))
		await process_frame
		await RenderingServer.frame_post_draw
		var path := OUTPUT+"/%04d.png" % frame
		if root.get_texture().get_image().save_png(path)!=OK:
			push_error("Frame write failed")
			quit(1)
			return
	print("AURELIA PR2 CAPTURE PASS ",take," renderer=",RenderingServer.get_current_rendering_method())
	quit(0)
