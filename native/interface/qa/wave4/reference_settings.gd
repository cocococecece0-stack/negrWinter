extends "res://tools/interface/journey.gd"
## Reference GUI acceptance. Exercises the shipping Controls and existing save owner.
func run():
	assert(OS.get_cmdline_user_args().has("--disposable"))
	root.disable_3d=true
	await boot()
	await press("settings")
	await press("picture")
	var desk=hub.surface
	assert(desk.items.has("quality2") and desk.items.has("quality0") and desk.items.has("quality1"))
	await press("quality1")
	assert(desk.draft.quality==1 and O.values.quality!=1)
	await press("fps1")
	await press("shadow1")
	var bar:HSlider=desk.rails.range
	touch(12,bar.global_position+Vector2(bar.size.x*.5,bar.size.y*.5),true)
	touch(12,bar.global_position+Vector2(bar.size.x*.5,bar.size.y*.5),false)
	await frames()
	assert(desk.draft.range>45 and desk.draft.range<100)
	var view:=root.scaling_3d_scale
	await press("render")
	assert(root.scaling_3d_scale!=view)
	await press("atmosphere")
	await press("haze")
	await press("apply")
	assert(O.values.quality==1 and O.values.fps==1 and Engine.max_fps==30)
	assert(O.values.range==desk.draft.range and O.values.range<100)
	assert(O.values.atmosphere==0 and O.values.haze==0 and not game.env.fog_enabled and not game.rain.visible)
	assert(absf(game.cam.far-4200.*O.values.range*.01)<.1)
	await press("reset")
	assert(desk.draft==O.DEFAULT or desk.draft.quality==O.DEFAULT.quality)
	await press("undo")
	assert(desk.draft==O.values and O.values.haze==0)
	await press("back")
	await press("controls")
	var rails=desk.rails
	assert(rails.has("camera_sense") and rails.has("aim_sense") and rails.has("button_scale") and rails.has("opacity"))
	await press("preview")
	assert(desk.preview)
	await press("preview")
	await press("resume")
	assert(hub.page=="title" and hub.surface==null)
	assert(O.values.fps==1)
	# Real touch route to the new world map, then preserve local expedition travel.
	await press("new")
	await press("confirm")
	await frames(8)
	game=current_scene
	hub=game.ui.hub
	pad=game.ui.touch
	assert(not hub.visible)
	var world_button:Array=pad.buttons.filter(func(b): return b[1]==pad.WORLD_MAP)
	assert(world_button.size()==1)
	await tap(world_button[0][0].get_center())
	assert(hub.visible and hub.page=="world" and hub.preview!=null)
	await frames(2)
	assert(hub.regions.has("LOCAL_ATLAS"))
	await tap(hub.regions.LOCAL_ATLAS.get_center())
	assert(not hub.visible and game.ui.menu=="map")
	game.command(KEY_8)
	await scene_changed
	await frames(10)
	game=current_scene
	var field=game.get_node("TouchControls").overlay
	hub=field.hub
	game.player.toggle_view()
	await frames(20)
	var camera:=root.get_camera_3d()
	hub.open("settings")
	await frames(3)
	assert(root.get_camera_3d()==camera, "Pause changed valid camera")
	hub.close()
	assert(not paused)
	print("REFERENCE_SETTINGS_PASS segments sliders fog precipitation range preview persistence world map and pause camera")
	quit()
