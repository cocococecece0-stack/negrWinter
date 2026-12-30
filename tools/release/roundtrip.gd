extends SceneTree
## Two local atlas stops can replace edge tiles before the next _process.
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
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send"},true)
	assert(city.travel(9))
	for frame in 8: await process_frame
	var grid = city.line.get_node("Surfaces").grid
	for n in 4:
		var old: WeakRef = weakref(city.tiles[Vector2i(122,0)])
		for port in [0,1]:
			demo.transit.toggle()
			assert(demo.transit.opened)
			demo.transit._local(port)
			demo.transit.toggle()
		assert(city.center==Vector2i(120,0) and city.tiles.size()==25)
		for frame in 3: await process_frame
		assert(old.get_ref()==null and grid.strips.size()==5)
		for strip in grid.strips:
			assert(is_instance_valid(strip) and strip.is_inside_tree() and strip.get_parent() in city.tiles.values())
		print("BOUND_STRIPS ",n," ",grid.strips.size())
	demo.queue_free()
	for i in 5: await process_frame
	assert(get_node_count()==1 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
	print("PASS same-tick port roundtrip")
	quit()
