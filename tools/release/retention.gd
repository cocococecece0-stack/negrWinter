extends "res://tools/four_city_qa/retention.gd"
## Same 400 weak references and population checks, but wait for the
## time-budgeted skyline to settle before comparing live node counts.
func _run():
	if not OS.get_cmdline_user_args().has("--release-qa") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	seed(9901)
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
			var far = city.horizon
			print("PENDING lap=",lap+1," city=",target," nodes=",get_node_count()," queue=",far.pending.size()," batches=",far.batches.size())
			# Elapsed simulation matters too. On different passes the last
			# sector can arrive before or after two AudioStreamPlayer3D nodes.
			var drained := 0 if far.pending.is_empty() else -1
			for frame in 60:
				await process_frame
				if drained<0 and far.pending.is_empty():
					drained = frame+1
			if drained<0 or not far.pending.is_empty():
				push_error("Skyline queue did not drain at %s" % target)
				quit(1)
				return
			print("SETTLED frames=",drained," sampled_at=62 batches=",far.batches.size())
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
	var final := _sample()
	assert(released==400 and final[0]==1 and final[1]==0)
	print("PASS: retired tiles released=",released," after teardown=",final)
	quit()
