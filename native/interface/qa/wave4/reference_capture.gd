extends "res://tools/interface/journey.gd"
## Real viewport evidence, not a UI mockup. The only positioning below is QA.
var out:=OS.get_environment("OUT")
func shot(name:String):
	await frames(3)
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	await frames(1)
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var img:=root.get_texture().get_image()
	assert(img and not img.is_empty())
	assert(img.save_png(out+"/"+name+".png")==OK)
	print("REFERENCE_FRAME ",name," ",img.get_size())

func run():
	assert(OS.get_cmdline_user_args().has("--disposable") and not out.is_empty())
	await boot()
	hub.close()
	await frames(10)
	game=current_scene
	hub=game.ui.hub
	assert(game.ready_to_play and not hub.visible)
	# Flight reference is in Atlas mountain region: real camera and flying state.
	game.hero.position=Vector3(25.,142.,102.)
	game.yaw=.27
	game.pitch=-.14
	game.camera_ready=false
	game.command(KEY_V)
	await frames(6)
	assert(game.flying)
	var forward:=InputEventKey.new()
	forward.physical_keycode=KEY_W
	forward.keycode=KEY_W
	forward.pressed=true
	Input.parse_input_event(forward)
	await frames(30)
	forward.pressed=false
	Input.parse_input_event(forward)
	await shot("04_flight")
	game.command(KEY_V)
	game.command(KEY_M)
	game.command(KEY_8)
	await scene_changed
	await frames(12)
	game=current_scene
	var field=game.get_node("TouchControls").overlay
	hub=field.hub
	var p=game.player
	# Real Morozov street at the known northern QA location, shoulder view.
	p.position=Vector3(110.,1.69,-91.4)
	p.rotation.y=-2.27
	p.camera.rotation.x=-.08
	game.districts.stream(p.position)
	await frames(8)
	p.toggle_view()
	await frames(20)
	await shot("03_walk")
	var before_camera:=root.get_camera_3d()
	hub.open("settings")
	await press("picture")
	assert(root.get_camera_3d()==before_camera)
	hub.surface.choose("quality1")
	hub.surface.choose("fps1")
	hub.surface.choose("shadow1")
	hub.surface.slide("render_slider",85.)
	hub.surface.rebuild()
	await press("apply")
	await shot("02_settings")
	await press("resume")
	field.open("ATLAS")
	await frames(4)
	field.atlas.choose(field,"FIT")
	await frames(6)
	await shot("01_map")
	field.close()
	print("REFERENCE_CAPTURE_PASS 4 actual viewport frames")
	quit()
