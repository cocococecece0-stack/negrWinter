extends SceneTree
const Stats = preload("stats.gd")
var failed := false

func _initialize():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	call_deferred("run")

func check(ok: bool, label: String):
	print("CHECK ",label," ",ok)
	if not ok: failed = true

func touch(game, id: int, action: int, canceled := false):
	var e := InputEventScreenTouch.new()
	e.index = id
	e.pressed = true
	e.canceled = canceled
	for b in game.ui.touch.buttons:
		if b[1]==action:
			e.position = b[0].get_center()
			game._input(e)
			return
	assert(false,"missing control "+str(action))

func run():
	seed(9901)
	root.disable_3d = true
	Stats.sample("start")
	var warm_resources := 0
	var warm_bytes := 0
	for lap in 3:
		assert(change_scene_to_file("res://native/main.tscn")==OK)
		for i in 5: await process_frame
		var game = current_scene
		var pad = game.ui.touch
		if lap==0:
			game.travel(0)
			pad.update_state()
			pad.press(KEY_E)
			game.command(KEY_E)
			for i in 142: await physics_frame
			assert(game.car.occupied and pad.driving)
			pad.press(KEY_C)
			assert(game.car.cockpit)
		else:
			check(game.car.occupied and game.car.cockpit,"resume driver and cabin")
		touch(game,1,pad.GAS)
		touch(game,2,KEY_SPACE)
		touch(game,3,KEY_LEFT)
		touch(game,1,pad.GAS,true)
		assert(not pad.held(pad.GAS) and pad.held(KEY_SPACE) and pad.pad.x<-.9)
		touch(game,1,pad.GAS)
		game.command(KEY_M)
		check(pad.hands.is_empty() and pad.pad==Vector2.ZERO,"atlas releases pedals")
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		assert(game.ui.menu=="map" and not pad.held(KEY_SPACE) and pad.pad==Vector2.ZERO)
		game.command(KEY_M)
		pad.update_state()
		touch(game,1,pad.GAS)
		touch(game,2,KEY_SPACE)
		game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		assert(paused and game.ui.menu=="hub" and game.ui.hub.visible and game.ui.hub.page=="pause" and pad.hands.is_empty() and pad.pad==Vector2.ZERO)
		game.command(KEY_ESCAPE)
		assert(not paused and not game.ui.hub.visible and game.ui.menu=="")
		game.command(KEY_M)
		pad.update_state()
		touch(game,4,KEY_8)
		touch(game,5,KEY_ESCAPE)
		check(game.entering_morozov and pad.hands.is_empty(),"no capture in deferred change")
		var retired: WeakRef = weakref(pad)
		for i in 6: await process_frame
		assert(retired.get_ref()==null)
		var demo = current_scene
		assert(demo.has_node("Mission"))
		var city = demo.districts
		city.signals=255
		demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send",
			"xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
		for zone in [8,9,10,9,0]:
			var t := Time.get_ticks_usec()
			assert(city.travel(zone))
			print("TRAVEL,",lap,",",zone,",",Time.get_ticks_usec()-t,",",get_node_count(),",",OS.get_static_memory_usage())
		for i in 8: await process_frame
		assert(city.district==0 and city.tiles.size()==25 and not city.journey.is_physics_processing())
		Stats.sample("arrival%d"%lap)
		demo.queue_free()
		for i in 8: await process_frame
		Stats.sample("unload%d"%lap)
		assert(get_node_count()==1 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
		if lap==1:
			warm_resources = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
			warm_bytes = OS.get_static_memory_usage()
		if lap==2:
			assert(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)<=warm_resources)
			assert(OS.get_static_memory_usage()<=warm_bytes+8*1024*1024)
	if not failed: print("PASS deferred transitions and cabin resume")
	quit(int(failed))
