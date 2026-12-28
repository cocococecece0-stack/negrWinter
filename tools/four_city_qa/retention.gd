extends SceneTree
## Disposable save directory only. Compare each city with itself after warm-up.
## Keep only weak references to the outgoing tiles, never the old scene graphs.
const ROUTE := [8, 9, 10, 0]
const ROUNDS := 4

func _initialize():
	call_deferred("_run")

func _sample() -> Array:
	return [get_node_count(), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), OS.get_static_memory_usage()]

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	if not city.travel(0):
		quit(1)
		return
	demo.player.set_physics_process(false)
	var baseline := {}
	var released := 0
	print("RETENTION columns: nodes, orphans, resources, objects, static_bytes")
	for lap in ROUNDS:
		for target in ROUTE:
			var old: Array[WeakRef] = []
			for tile in city.tiles.values():
				old.append(weakref(tile))
			demo.transit.toggle()
			demo.transit.choose(target)
			await process_frame
			await process_frame
			if city.district != target or city.tiles.size() != 25 or old.size() != 25:
				push_error("Wrong city or streamed tile count at %s" % target)
				quit(1)
				return
			for ref in old:
				if ref.get_ref() != null:
					push_error("Retained tile after transfer to %s" % target)
					quit(1)
					return
				released += 1
			var now := _sample()
			print("RETENTION lap=",lap+1," city=",target," ",now)
			if lap == 1:
				baseline[target] = now
			elif lap > 1:
				var prior: Array = baseline[target]
				if now[0] != prior[0] or now[1] > prior[1]:
					push_error("Scene population changed after warm-up at %s" % target)
					quit(1)
					return
	demo.queue_free()
	await process_frame
	await process_frame
	print("PASS: retired tiles released=",released," after teardown=",_sample())
	quit()
