extends SceneTree
## Fixed camera survey, not a traversal or image-based diagnosis.
func _initialize():
	if OS.get_environment("BOOT_FIXTURE").is_empty() or not OS.get_user_data_dir().begins_with(OS.get_environment("BOOT_FIXTURE")+"/"):
		quit(2)
		return
	run.call_deferred()

func run():
	seed(9901)
	root.disable_3d = true
	assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
	for i in 6: await process_frame
	var demo = current_scene
	var city = demo.districts
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	city.signals = 255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	var cam := Camera3D.new()
	root.add_child(cam)
	var checks := 0
	for zone in [0,8,9,10]:
		assert(city.travel(zone))
		var h = city.horizon
		print("ENTRY ",zone," hero=",demo.player.position," horizon=",h.report()," pc=",h.pc," far=",h.radius)
		if zone==10: continue
		var key: Vector2i = [Vector2i(0,-9),Vector2i(80,-9),Vector2i(120,-2)][h.family]
		var target := Vector3(key.x*100.,13.,key.y*100.)
		for depth in [1349,1351,970,760,710,431,429,339,337,260,249,201]:
			var eye: Vector3 = target + Vector3.BACK*depth
			if zone==9 and depth>431: continue
			city.stream(eye)
			if h.family!=maxi(0,zone-7): continue
			cam.near = demo.player.camera.near
			cam.far = h.radius
			cam.position = eye
			cam.look_at(target)
			var queued: int = h.pending.size()
			h._build(2048,0)
			h._select(cam,eye)
			var selected := []
			for group in h.members:
				if key in h.members[group]: selected.append(group)
			selected.sort()
			var walls: bool = h.WALL in selected
			var land: bool = h.LAND in selected
			var detail := []
			for group in selected:
				var item: MultiMeshInstance3D = h.batches[group]
				detail.append([group,item.visibility_range_begin,item.visibility_range_end,item.visible,item.multimesh.visible_instance_count])
			var tile: bool = city.tiles.has(key)
			var ring: bool = h.family==1 and (h.center-key).length()<=4.
			var state := {"district":zone,"eye":str(eye),"target":str(target),"metres":depth,
				"near":cam.near,"far":cam.far,"projection_far":cam.get_camera_projection().get_z_far(),"in_frustum":cam.is_position_in_frustum(target),"tile":tile,"service_ring":ring,
				"queued_before":queued,"resident":h.residents.has(key),"draw_groups":detail,
				"wall":walls,"land":land,"outer_split":not tile and not ring and walls!=land}
			if h.residents.has(key):
				var cell = h.residents[key]
				state["box_groups"] = cell.boxes.keys()
				state["lot_bounds"] = str(cell.lots[0].bounds) if cell.lots.size() else ""
			print("HLOD ",JSON.stringify(state))
			checks += 1
			assert(h.pending.is_empty())
	assert(checks>=28)
	cam.free()
	unload_current_scene()
	for i in 12: await process_frame
	print("PASS HLOD state samples ",checks)
	quit()
