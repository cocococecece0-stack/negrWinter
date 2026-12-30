extends SceneTree
## Real CharacterBody movement. Short turns straddle the same kerb.
## Timings are wall intervals between physics callbacks, not GPU frames.
const Stats = preload("stats.gd")

func _initialize():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	call_deferred("run")

func run():
	seed(9901)
	root.disable_3d = true
	var zone := int(OS.get_cmdline_user_args()[-1])
	assert(zone in [0,8,9])
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 5: await process_frame
	current_scene.command(KEY_M)
	current_scene.command(KEY_8)
	for i in 5: await process_frame
	var demo = current_scene
	var p = demo.player
	var city = demo.districts
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send",
		"xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(zone))
	var start: Vector3 = city.point(zone)
	p.position = start+Vector3(46,1,300 if zone==9 else 0)
	p.rotation = Vector3.ZERO
	city.stream(p.position)
	for i in 20: await physics_frame
	var home: Vector2i = city.center
	var churn := 0
	for lap in 2:
		var changes := 0
		var turn := 0
		for goal in [51.35,48.65,51.35,48.65,51.35,48.65,51.35,48.65,54.,46.]:
			var delta: float = start.x+goal-p.position.x
			p.touch_move = Vector2(signf(delta),0.)
			for tick in 180:
				var prior: Vector2i = city.center
				var t := Time.get_ticks_usec()
				await physics_frame
				var dt := Time.get_ticks_usec()-t
				var change := int(prior!=city.center)
				print("STEP,",zone,",",lap,",",turn,",",tick,",",p.position.x,",",dt,",",change)
				assert(city.tiles.size()==25 and p.position.is_finite() and p.position.y>0.)
				if turn<8: churn+=change
				changes+=change
				if (p.position.x-start.x-goal)*signf(delta)>=0.: break
			assert(absf(p.position.x-start.x-goal)<.15,"blocked at "+str(p.position))
			if turn==8: assert(city.center==home+Vector2i.RIGHT)
			if turn==9: assert(city.center==home)
			turn+=1
		p.touch_move = Vector2.ZERO
		Stats.sample("cross%d"%lap)
		print("CROSS ",zone," lap=",lap," changes=",changes," churn=",churn)
	demo.queue_free()
	for i in 8: await process_frame
	Stats.sample("unload")
	if churn!=0:
		print("FAIL short turns rebuilt ",churn," times")
		quit(1)
		return
	print("PASS boundary ",zone)
	quit()
