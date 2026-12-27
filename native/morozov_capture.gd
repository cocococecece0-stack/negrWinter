extends SceneTree
## CI-only actual viewport images. No mockups or headless render claims.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const OUTPUT := "/tmp/morozov-frames"

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Morozov capture requires a real display renderer.")
		quit(2)
		return
	if OS.get_cmdline_user_args().has("--city-render-test"):
		var mobile_demo = Demo.instantiate()
		mobile_demo.sandbox_run = true
		root.add_child(mobile_demo)
		mobile_demo.mission._set_stage(3)
		mobile_demo.mission._process(.016)
		mobile_demo.districts.signals = 255
		mobile_demo.player.set_physics_process(false)
		mobile_demo.player.viewmodel.hide()
		mobile_demo.get_node("MissionHUD").hide()
		mobile_demo.get_node("TouchControls").hide()
		if RenderingServer.get_current_rendering_method()!="mobile" or not is_equal_approx(root.scaling_3d_scale,1.):
			push_error("Expected Mobile renderer at native internal scale")
			quit(1)
			return
		if await _measure(mobile_demo):
			print("CITY MOBILE PASS ",RenderingServer.get_current_rendering_method())
			quit(0)
		else:
			quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.player.set_physics_process(false)
	demo.player.global_position = Vector3(0, 1.10, 19)
	demo.player.camera.look_at(Vector3(-1.5, 1.70, 6.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var weather = demo.get_node("Weather")
	for index in 3:
		weather.set_weather(index)
		await create_timer(.4).timeout
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var name: String = ["blue-hour", "night", "blizzard"][index]
		if root.get_texture().get_image().save_png(OUTPUT + "/" + name + ".png") != OK:
			push_error("Could not capture Morozov " + name)
			quit(1)
			return
	weather.set_weather(0)
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.player.viewmodel.hide()
	demo.player.global_position = Vector3(-.85, 1.0, 18.5)
	demo.player.camera.look_at(Vector3(-3.0, .72, 16.0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + "/parked-car.png") != OK:
		quit(1)
		return
	for shot in [["workshop", Vector3(15,1,7.6),Vector3(15,1.3,2)],["flat",Vector3(-15,1,7.6),Vector3(-15,1.3,2)],["collapse",Vector3(-4,1,10),Vector3(-3.8,5,0)]]:
		demo.player.global_position = shot[1]
		demo.player.camera.look_at(shot[2])
		if shot[0] == "collapse":
			demo.structure.damage_section(demo.structure.sections[0],100.0)
			await create_timer(.48).timeout
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT + "/" + shot[0] + ".png") != OK:
			quit(1)
			return
	demo.structure.rewind_all()
	demo.get_node("MissionHUD").show()
	demo.mission._set_stage(3)
	demo.player.global_position = Vector3(0, 1, 19)
	demo.player.camera.look_at(Vector3(-1.5, 1.70, 6.0))
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if not demo.mission.completed or root.get_texture().get_image().save_png(OUTPUT + "/extraction.png") != OK:
		quit(1)
		return
	demo.transit.toggle()
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + "/district-map.png") != OK:
		quit(1)
		return
	# Camera-only tour. Unlock is transient and never writes the campaign.
	demo.districts.signals = 255
	for index in [3,8]:
		if not demo.transit.opened: demo.transit.toggle()
		demo.transit.choose(index)
		demo.player.set_physics_process(false)
		demo.player.camera.look_at(demo.districts.relay(index)+Vector3.UP*4)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		# The headless renderer cannot read instance buffers. Validate them here.
		var checked := false
		for batch in demo.districts.tiles[demo.districts.center].get_children():
			if batch is MultiMeshInstance3D and batch.material_override == demo.districts.basic:
				var ground_id := roundi(batch.multimesh.get_instance_custom_data(0).r * 4.0)
				var road_id := roundi(batch.multimesh.get_instance_custom_data(1).r * 4.0)
				checked = ground_id == (4 if index == 8 else 2) and road_id == 1
		if not checked:
			push_error("District material IDs failed to round trip")
			quit(1)
			return
		var filename := "river-port" if index == 3 else "aurelia"
		if root.get_texture().get_image().save_png(OUTPUT + "/" + filename + ".png") != OK:
			quit(1)
			return
	demo.get_node("MissionHUD").hide()
	for shot in [["skybridge",Vector3(1,49,-103),Vector3(87,50,-103)],["avenue",Vector3(1,1,-44),Vector3(1,24,-100)],["gardens",Vector3(-8,2,320),Vector3(-33,5,330)],["night",Vector3(3,49,-103),Vector3(96,57,-103)]]:
		if shot[0]=="night": demo.districts.chapter.lighting(true,false)
		demo.player.position = demo.districts.point(8)+shot[1]
		demo.districts.stream(demo.player.position)
		demo.player.camera.look_at(demo.districts.point(8)+shot[2])
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT+"/aurelia-"+shot[0]+".png") != OK:
			quit(1)
			return
	demo.districts.travel(1)
	var origin: Vector3 = demo.districts.point(1)
	for shot in [["road-detail", Vector3(1.7, .22, 18), Vector3(0, -.08, 14)], ["brick-detail", Vector3(-29, 1.1, 12), Vector3(-26, 3, 21)]]:
		demo.player.position = origin + shot[1]
		demo.player.camera.look_at(origin + shot[2])
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(OUTPUT + "/" + shot[0] + ".png") != OK:
			quit(1)
			return
	if not await _measure(demo):
		quit(1)
		return
	print("MOROZOV_CAPTURE PASS: seventeen Godot viewport frames, ", RenderingServer.get_current_rendering_method())
	quit(0)

func _measure(demo) -> bool:
	# Internal render checks only. Do not persist extra images.
	root.size = Vector2i(640,360)
	demo.world.progress["aurelia_stage"] = 3
	demo.world.progress["aurelia_ending"] = "send"
	demo.world.progress["xinhai_canal"] = 3
	demo.world.progress["xinhai_grid"] = 7
	for sample in [[0,Vector3(0,1.1,19),Vector3(-1.5,1.7,6)],
		[8,Vector3(0,1.65,-42),Vector3(1,0,-54)],
		[9,Vector3(0,1.7,0),Vector3(24,-.6,3)],
		[10,Vector3(0,2.,32),Vector3(0,3.,8)]]:
		if not demo.districts.travel(sample[0]):
			push_error("Cannot enter render check")
			return false
		if sample[0]==0: demo.get_node("Weather").set_weather(2)
		if sample[0]==8:
			demo.districts.chapter.lighting(true,false)
			demo.districts.chapter.set_rain(true,false)
		var base: Vector3 = demo.districts.point(sample[0])
		demo.player.position = base+sample[1]
		demo.player.camera.look_at(base+sample[2])
		for tick in 3: await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame==null or frame.is_empty():
			return false
		frame.resize(64,36,Image.INTERPOLATE_BILINEAR)
		var low := 1.
		var high := 0.
		for y in range(4,32):
			for x in range(4,60):
				var value := frame.get_pixel(x,y).get_luminance()
				low = minf(low,value)
				high = maxf(high,value)
		print("CITY LIGHT RANGE ",sample[0]," ",low," ",high,
			" draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" shadow_primitives=",root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		if high-low<.03:
			push_error("Flat city frame")
			return false
	return true
