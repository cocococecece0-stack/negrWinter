extends Node
## Only copied into disposable editor test projects. Never packaged or installed globally.
const PREFIX := "BOOT4 "
var headless := DisplayServer.get_name() == "headless"
var finished := false
var world_seen := false
var first := true
var chosen := false
var menu_frames := 0
var moving := false
var start := Vector3.ZERO
var held := false
var last := 0
var began := 0
var intervals := PackedInt64Array()
var duration := 0
var shot_path := ""
var sent := 0
var debug_label: Label

func _init():
	process_mode=Node.PROCESS_MODE_ALWAYS
	mark("autoload_init")

func mark(event: String, detail := {}):
	print(PREFIX, JSON.stringify({"us":Time.get_ticks_usec(),"event":event,"detail":detail}))

func _ready():
	seed(9901)
	duration = int(OS.get_environment("BOOT_SECONDS")) * 1000000
	shot_path = OS.get_environment("BOOT_SHOTS")
	mark("autoload_ready",{"version":Engine.get_version_info().hash,"os":OS.get_name(),
		"method":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"device":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),
		"window":str(get_window().size),"physics_hz":Engine.physics_ticks_per_second})
	if OS.get_cmdline_user_args().has("--boot-overlay"):
		var layer := CanvasLayer.new()
		layer.layer = 120
		add_child(layer)
		debug_label = Label.new()
		layer.add_child(debug_label)
		debug_label.position = Vector2(80,20)
	if headless:
		get_tree().process_frame.connect(observe)
	else:
		RenderingServer.frame_post_draw.connect(observe)

func capture(tag: String):
	if not headless and not shot_path.is_empty():
		var frame := get_viewport().get_texture().get_image()
		mark("capture",{"tag":tag,"size":str(frame.get_size()),"error":frame.save_png(shot_path+"/"+tag+".png")})

func counters() -> Dictionary:
	var vp := get_viewport()
	var result := {"static":OS.get_static_memory_usage(),"nodes":get_tree().get_node_count(),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"scale":vp.scaling_3d_scale,"msaa":vp.msaa_3d}
	if not headless:
		result["gpu_bytes"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		result["draws"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		result["primitives"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	return result

func observe():
	var now := Time.get_ticks_usec()
	var scene := get_tree().current_scene
	if finished or not scene: return
	if first:
		first = false
		mark("first_tick" if headless else "first_draw",{"scene":scene.scene_file_path})
		capture("first")
	if scene.scene_file_path != "res://native/main.tscn": return
	if not chosen and scene.ready_to_play and scene.ui.menu=="hub":
		var hub=scene.ui.hub
		if hub.page not in ["title","new"]: return
		menu_frames+=1
		if menu_frames<2: return
		var key_id:="continue" if OS.get_environment("BOOT_LEGACY")=="1" else ("confirm" if hub.page=="new" else "new")
		if not hub.buttons.has(key_id): return
		var at:Vector2=hub.buttons[key_id].get_global_rect().get_center()
		mark("touch",{"id":key_id,"position":str(at)})
		for down in [true,false]:
			var ev:=InputEventScreenTouch.new()
			ev.position=at
			ev.pressed=down
			get_viewport().push_input(ev,true)
		menu_frames=0
		chosen=key_id!="new"
		return
	if not chosen or get_tree().paused: return
	if not world_seen:
		if not scene.ready_to_play or scene.ui.menu != "" or scene.city.solids.is_empty(): return
		if get_viewport().get_camera_3d() != scene.cam or not scene.is_physics_processing(): return
		world_seen = true
		mark("world_tick" if headless else "world_draw",counters())
		capture("world")
		last = now
	else:
		intervals.append(now-last)
		last = now
	if debug_label and intervals.size()%8 == 0:
		debug_label.text = "%d ms  •  %d nodes  •  %d MiB" % [now/1000,get_tree().get_node_count(),OS.get_static_memory_usage()/1048576]
	if not held and not moving and scene.grounded:
		start = scene.hero.position
		held = true
		sent = now
		key(true)
		mark("input_sent",{"key":"W","at":str(start),"solids":scene.city.solids.size(),"stage":scene.stage,"quality":scene.quality})
	if moving and now-began >= duration:
		mark("done",{"frames_us":Array(intervals),"end":counters()})
		set_physics_process(false)
		finished = true
		call_deferred("drain")

func drain():
	get_tree().unload_current_scene()
	OS.delay_msec(120) # Drain asynchronous audio playback after the measured interval.
	for i in 8: await get_tree().process_frame
	mark("unload",counters())
	get_tree().quit()

func key(down: bool):
	var e := InputEventKey.new()
	e.keycode = KEY_W
	e.physical_keycode = KEY_W
	e.pressed = down
	Input.parse_input_event(e)

func _physics_process(_delta):
	if not held: return
	var scene := get_tree().current_scene
	if scene and Input.is_key_pressed(KEY_W) and Vector2(scene.hero.position.x-start.x,scene.hero.position.z-start.z).length() > .0001:
		began = Time.get_ticks_usec()
		mark("accepted",{"to":str(scene.hero.position),"dt_us":began-sent})
		held = false
		moving = true
		key(false)
