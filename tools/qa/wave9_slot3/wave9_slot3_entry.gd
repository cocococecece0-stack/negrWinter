extends SceneTree
## No field preloads. Measure the actual project entry, native title controls,
## expedition, save and Continue without populating a slot or moving the avatar.
var start_us := 0
var last_us := 0
var phase := ""
var frames := PackedInt64Array()
var running := true
var hz := 60
var peak_nodes := 0
var peak_static := 0
var elapsed := 0

func _initialize():
	start_us = Time.get_ticks_usec()
	last_us = start_us
	hz = 30 if "--30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second = hz
	seed(7301)
	call_deferred("run")

func _process(_dt):
	if not running: return false
	var now := Time.get_ticks_usec()
	frames.append(now-last_us)
	last_us = now
	peak_nodes = maxi(peak_nodes, get_node_count())
	peak_static = maxi(peak_static, OS.get_static_memory_usage())
	return false

func mark(label:String):
	var now := Time.get_ticks_usec()
	if not phase.is_empty() and not frames.is_empty():
		frames.sort()
		var n := frames.size()
		print("STEP ",JSON.stringify({"phase":phase, "ms":(now-elapsed)/1000., "at_ms":(now-start_us)/1000.,
			"n":n, "p50_us":frames[n/2], "p95_us":frames[int(n*.95)], "p99_us":frames[int(n*.99)], "max_us":frames[n-1],
			"nodes":get_node_count(), "peak_nodes":peak_nodes, "objects":Performance.get_monitor(Performance.OBJECT_COUNT),
			"static_bytes":OS.get_static_memory_usage(), "peak_static_bytes":peak_static}))
	frames.clear()
	phase = label
	elapsed = now

func wait_for(test:Callable, label:String)->bool:
	var deadline := Time.get_ticks_msec()+100000
	while running and Time.get_ticks_msec()<deadline:
		if test.call(): return true
		# Let the real loader thread run even at fixed-fps in a dummy display.
		OS.delay_msec(1)
		await process_frame
	fail(label)
	return false

func fail(reason:String):
	running = false
	push_error(reason)
	quit(1)

func button(front,key:String)->bool:
	for i in 3: await process_frame
	var b:Button = front.buttons[key]
	if not b.is_visible_in_tree() or b.disabled:
		fail("unavailable action "+key)
		return false
	var center := b.get_global_rect().get_center()
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 1
		e.position = center
		e.pressed = down
		root.push_input(e,true)
		await process_frame
	return true

func boot(fresh:bool)->bool:
	var entry:String = ProjectSettings.get_setting("application/run/main_scene")
	var mode := "new" if fresh else "continue"
	mark(mode+"_shell")
	if change_scene_to_file(entry)!=OK:
		fail(entry)
		return false
	if not await wait_for(func():return current_scene and current_scene.name=="BootShell" and is_instance_valid(current_scene.front),"BootShell"): return false
	var front = current_scene.front
	if fresh and front.active_record.state!="empty":
		fail("Fresh temporary slot required")
		return false
	mark(mode+"_title")
	if not await button(front,mode): return false
	if fresh:
		if not await button(front,"confirm"): return false
		if not await wait_for(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu=="","main.tscn"): return false
		for i in 6: await process_frame
		current_scene.ui.touch.press(KEY_M)
		if current_scene.ui.menu!="map":
			fail("map did not open")
			return false
		mark("morozov")
		current_scene.ui.touch.press(KEY_8)
	if not await wait_for(func():return current_scene and current_scene.has_node("Mission"),"Morozov Field"): return false
	if current_scene.world.transient:
		fail("transient world")
		return false
	print("FIELD ",mode," ",current_scene.scene_file_path," ",current_scene.player.position," ",current_scene.save_slot)
	mark(mode+"_settling")
	for i in hz*2: await physics_frame
	mark(mode+"_street")
	for i in hz*8: await physics_frame
	mark(mode+"_saved")
	return true

func run():
	if not OS.is_debug_build() or not "--disposable" in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	print("SLOT3 ",Engine.get_version_info().string," ",DisplayServer.get_name()," ",RenderingServer.get_current_rendering_method()," ",hz)
	if not await boot(true): return
	var prev:WeakRef = weakref(current_scene)
	var slot:String = current_scene.save_slot
	if not current_scene.world.save_world():
		fail("street save")
		return
	if not await boot(false): return
	if prev.get_ref()!=null or slot!=current_scene.save_slot:
		fail("old field retained or slot changed")
		return
	current_scene.queue_free()
	for i in 10: await process_frame
	mark("done")
	print("WAVE9_SLOT3_ENTRY_PASS ",hz)
	quit(0)
