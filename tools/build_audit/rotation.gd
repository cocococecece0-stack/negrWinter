extends SceneTree
## Resident view / activation QA. Preconditions unlock existing district links.
## This does not represent a continuous trip along the motorway.
var shots:=OS.get_environment("W4_SHOTS")
var visible:=DisplayServer.get_name()!="headless"
var timings:=[]
var film
var game
var events:=0
var samples:=[]
func _initialize():
	if not OS.is_debug_build() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	call_deferred("run")

func tick(n:int):
	for i in n: await process_frame

func shot(id:String):
	if not visible or shots.is_empty(): return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var name:=shots+"/"+id+".png"
	assert(im.save_png(name)==OK)
	print("SHOT ",id," ",FileAccess.get_sha256(name)," ",root.get_camera_3d().global_position if root.get_camera_3d() else Vector3.ZERO,
		" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" gpu=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

func run():
	seed(223707)
	var buses:=AudioServer.bus_count
	var start:=Time.get_ticks_msec()
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	game=current_scene
	await tick(3)
	assert(game.ready_to_play and game.get_node("CutsceneDirector").mode=="")
	await shot("pacific")
	game.command(KEY_M)
	game.command(KEY_8)
	await scene_changed
	game=current_scene
	await tick(6)
	film=game.get_node("CutsceneDirector")
	assert(game.has_node("Mission") and not film.fallback)
	game.districts.signals=255
	game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send",
		"xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	for lap in (1 if visible else 10):
		for zone in [0,8,9,10,0]:
			var stamp:=Time.get_ticks_usec()
			assert(game.districts.travel(zone))
			timings.append(Time.get_ticks_usec()-stamp)
			await tick(4 if visible else 14)
			assert(game.districts.tiles.size()==25 and game.districts.district==zone)
			assert(game.get_node("CutsceneDirector")==film and film.audio.pool.size()==8)
			if not visible: assert(film.audio.zone==maxi(0,zone-7))
			if visible and timings.size()<5: await shot("region_"+str(zone))
			samples.append([lap,zone,timings.back(),OS.get_static_memory_usage(),get_node_count(),int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])
		film.audio.space("cabin")
		film.audio.space("hall")
		film.audio.space("street")
		game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		print("ROTATION ",samples.slice(-5))
	assert(game.world.save_world())
	var weak:WeakRef=weakref(film)
	unload_current_scene()
	OS.delay_msec(180)
	await tick(12)
	assert(not weak.get_ref() and AudioServer.bus_count==buses and get_node_count()==1)
	print("PASS rotation ",timings.size()," elapsed_ms=",Time.get_ticks_msec()-start," orphan=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	quit()
