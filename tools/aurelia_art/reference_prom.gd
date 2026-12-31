extends "res://tools/interface/journey.gd"
## Real title -> new disposable slot -> normal field entry -> Aurelia transit.
## No fake render, no user save. Identical source coordinates, FOV and weather.
var out:=OS.get_environment("V4_CAPTURES")
func flush():
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	await frames(3)
func run():
	assert("--disposable" in OS.get_cmdline_user_args() and "--interactive" in OS.get_cmdline_user_args() and not OS.get_environment("XDG_DATA_HOME").is_empty())
	assert(not out.is_empty() and DisplayServer.get_name()!="headless")
	seed(22041)
	RenderingServer.render_loop_enabled=false
	root.disable_3d=true
	await boot()
	await flush()
	await press("new")
	await flush()
	await press("confirm")
	for i in 30:
		await flush()
		if current_scene and current_scene.ready_to_play and not paused and not current_scene.ui.hub.visible: break
	game=current_scene
	assert(game.ready_to_play and not paused)
	game.command(KEY_M)
	await frames(2)
	game.command(KEY_8)
	for i in 120:
		if current_scene.has_node("Mission"): break
		await process_frame
	var demo=current_scene
	assert(demo.has_node("WorldDetail"))
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city=demo.districts
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(8)
	assert(city.aurelia and not demo.transit.opened)
	demo.player.set_physics_process(false)
	demo.player.rotation=Vector3.ZERO
	for key in ["TouchControls","MissionHUD"]: demo.get_node(key).hide()
	demo.player.viewmodel.hide()
	root.disable_3d=false
	var live=demo.get_node("WorldDetail")
	var director=demo.get_node("RenderV4")
	var climate=demo.get_node("Climate")
	city.chapter.lighting(false,false)
	city.chapter.set_rain(true,false)
	for i in 21: await process_frame
	city.chapter.set_rain(false,false)
	climate.state.film_mm[1]=.098
	director.present(17.9,"clear",true)
	var camera:Camera3D=demo.player.camera
	for angle in [
		["pier",Vector3(6954.6,1.61,252.8),Vector3(6955.5,1.8,298.)],
		["water",Vector3(6955.1,1.64,315.),Vector3(6920.,2.,343.)],
		["cafe",Vector3(8371.2,1.55,9.8),Vector3(8373.4,2.6,26.)]]:
		if "--pier-only" in OS.get_cmdline_user_args() and angle[0]!="pier": continue
		camera.fov=55.
		demo.player.position=angle[1]-camera.position
		city.stream(demo.player.position)
		camera.look_at(angle[2])
		for i in 56: await process_frame
		climate.state.film_mm[1]=.098
		director.present(17.9,"clear",true)
		for i in 6: await process_frame
		assert(director.light.chosen=="clear" and climate.wetness>.5)
		# World coast streaming and actual scene visibility settle before readback.
		await flush()
		var t:=Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		var image:=root.get_texture().get_image()
		assert(image and image.save_jpg(out.path_join(angle[0]+".jpg"),.96)==OK)
		var id: String="cafe" if angle[0]=="cafe" else "pier"
		assert(live.loaded.has(id))
		var p:Node3D=live.loaded[id].get_node_or_null("AureliaPromenade")
		if p:
			var geo=preload("res://native/country/geo.gd")
			for key in city.chapter.skyline.cells:
				assert(geo.margin(Vector2(key)*100.+geo.xz(geo.SHIFT[1]),1)<=0.,"Proxy beyond chart "+str(key))
			print("SKYLINE_CHART_PASS ",city.chapter.skyline.cells.size()," real chart cells")
			if p.has_meta("moorings"): print("REAL_WATER_MOORINGS ",p.get_meta("moorings"))
		var n:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var triangles:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var gpu:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		print("PROMENADE_FRAME ",angle[0]," FOV ",camera.fov," actual_eye ",camera.global_position," look ",angle[2]," wet ",climate.wetness," captured_ms ",(Time.get_ticks_usec()-t)*.001," calls ",n," triangles ",triangles," video ",gpu," art=",is_instance_valid(p))
	print("PROMENADE_CAPTURE_PASS")
	quit()
