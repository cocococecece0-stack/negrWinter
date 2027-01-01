extends "res://native/human_v3/qa/encounters.gd"
## Absolute script path works against both checkouts. Keep traversal on the
## original scene. One temporary portrait lens in the live World3D. No hiding
## coats, hands or background, no camera or lighting edits in the main game.
func lighting(label:String, actor):
	await photograph(label, actor, "bad9ff")
	if label!="courier": return
	# The production shop door and interior. Start the walk at its outside
	# approach. Move through the opening before taking the warmer reading.
	if p.shoulder.enabled:p.toggle_view()
	var origin:Vector3=demo.interiors.suites["shop"].get_parent_node_3d().global_position
	await spawn(origin+Vector3(0,0,4.66))
	check(not stream.inside,"outside")
	aim_at(origin+Vector3(0,1.35,3.5))
	keyboard(KEY_E)
	await ticks(20)
	check(demo.interiors.door_colliders["morozov/north/demo/shop/door"].position.x>1.,"shop door")
	await go(origin+Vector3(0,0,1.1))
	await go(origin+Vector3(1.8,0,1.1))
	check(stream.zone=="morozov/shop" and stream.inside and stream.active!=null,"shop entry")
	check(not demo.get_node("Snowfall").particles.visible,"sheltered")
	if not p.shoulder.enabled:p.toggle_view()
	await ticks(15)
	await photograph("shop",actor,"ffd3ac")

func photograph(label:String,actor,tone:String):
	var held:=paused
	paused=true
	var view:=SubViewport.new()
	view.size=Vector2i(288,324)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.world_3d=actor.get_world_3d()
	root.add_child(view)
	var cam:=Camera3D.new()
	view.add_child(cam)
	cam.fov=29.
	cam.near=.035
	cam.far=4.6
	var pair=framing(actor)
	cam.look_at_from_position(pair[0],pair[1])
	cam.make_current()
	var key:=OmniLight3D.new()
	key.omni_range=1.37
	key.light_energy=.79
	key.light_color=Color(tone)
	view.add_child(key)
	key.global_position=cam.global_position+cam.global_basis*Vector3(.22,.25,-.25)
	var climate=demo.get_node("Climate")
	var output:=OS.get_environment("NW_CAST_DIR")
	for i in 2:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var frame:=view.get_texture().get_image()
	var roi=frame.get_region(Rect2i(116,122,56,80))
	roi.resize(1,1,Image.INTERPOLATE_LANCZOS)
	var color=roi.get_pixel(0,0)
	check(color.v>.024 and color.v<.998,"visible close-up "+label)
	if output.is_absolute_path() and not output.begins_with(ProjectSettings.globalize_path("res://")):
		check(frame.save_png(output.path_join(label+".png"))==OK,"capture "+label)
	print("FIELD ",label," lens=",pair," fov=",cam.fov," seconds=",climate.clock.seconds,
		" weather=",climate.weather.mode," snow=",climate.snowfall," rain=",climate.rainfall,
		" room=",stream.zone," key=",tone," roi=",color," draws=",view.get_render_info(
		Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" method=",RenderingServer.get_current_rendering_method()," driver=",RenderingServer.get_current_rendering_driver_name())
	view.free()
	paused=held

# On small render workers, continue an actual northern save directly from
# BootShell. Avoid constructing the Atlas first. The same travel and USE
# gates still run. A missing save must be a test failure.
func launch():
	if not OS.get_cmdline_user_args().has("--field-continue"):
		await super.launch()
		return
	assert("cast-restart-" in OS.get_environment("XDG_DATA_HOME"))
	root.disable_3d=true
	assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
	var limit:=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<limit:
		await process_frame
		if current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU:break
	assert(current_scene.front.active_record.state=="ok")
	current_scene.front.choose("continue")
	while Time.get_ticks_msec()<limit:
		await process_frame
		if current_scene and current_scene.has_node("Mission") and current_scene.get("player")!=null:break
	demo=current_scene
	assert(demo.has_node("Mission"))
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	p=demo.player
	city=demo.districts
	stream=p.interior_world
	touch=demo.get_node("TouchControls")
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	print("FIELD_CONTINUE ",demo.scene_file_path)
