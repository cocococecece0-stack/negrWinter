extends SceneTree
## Same-city atlas selections must not discard a live CanalExpress visit.
func _initialize():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	call_deferred("run")

func run():
	root.disable_3d = true
	seed(9901)
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send",
		"xinhai_canal":3,"xinhai_grid":7,"xinhai_yards":1},true)
	assert(city.travel(9))
	for i in 62: await process_frame
	var count := 0
	var lost := 0
	for n in 12:
		if n%4==0: city.canal.visit(city,0)
		var mode := [3,1,2][n%3] as int
		city.line.set_sky(mode)
		var line: WeakRef = weakref(city.line)
		demo.transit.toggle()
		assert(demo.transit.opened)
		var before := Time.get_ticks_usec()
		demo.transit.choose(9)
		var elapsed := Time.get_ticks_usec()-before
		var replaced := int(line.get_ref()!=city.line)
		var changed := int(city.line.sky.mode!=mode)
		count += replaced
		lost += changed
		print("REVISIT,",n,",",elapsed,",",replaced,",",changed,",",OS.get_static_memory_usage())
		assert(not demo.transit.opened and city.tiles.size()==25 and city.line.grid==7 and city.line.machines==1)
		assert(demo.player.position==city.point(9)+Vector3(0,1,43) and demo.player.velocity.is_zero_approx())
		for tick in 2: await process_frame
	var old: WeakRef = weakref(city.line)
	demo.world.progress.xinhai_yards = 2
	assert(city.travel(9) and city.line.machines==2)
	for frame in 3: await process_frame
	assert(old.get_ref()==null)
	demo.world.progress.xinhai_yards = 1
	var retired: WeakRef = weakref(city.line)
	assert(city.travel(0))
	for tick in 3: await process_frame
	assert(retired.get_ref()==null)
	assert(city.travel(9) and city.line.machines==1 and city.line.grid==7)
	demo.queue_free()
	for tick in 5: await process_frame
	assert(get_node_count()==1 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
	print("RELOADS ",count," SKY_RESETS ",lost)
	if count==0 and lost==0: print("PASS resident express and sky")
	quit(int(count!=0 or lost!=0))
