extends "res://tools/rendering_v4/route.gd"
## Three fixed real Atlas lenses. Retain the production optical proxy and capture
## the actual gameplay viewport after a fixed number of 30 Hz simulation steps.
func snap(id: String, h: float, weather: String):
	director.present(h,weather,true)
	await wait(7)
	assert(director.light.chosen==weather and director.sea.bank.visible)
	print("CLOUD_CAMERA ",id," ",director.view().global_transform)
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	await wait(2)
	emit_row(id,0,weather,h)
func _run():
	assert("--disposable" in args and OS.get_environment("XDG_DATA_HOME").contains("campaign-rv4-"))
	RenderingServer.render_loop_enabled=false
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await wait(7)
	game=current_scene
	game.ui.toggle("")
	game.ui.hide()
	director=game.get_node("RenderV4")
	cam=game.cam
	game.set_physics_process(false)
	game.set_process(false)
	paused=false
	cam.make_current()
	cam.position=Vector3(25.,137.,102.)
	cam.look_at(game.points[2]+Vector3.UP*21.)
	await snap("01-forge",17.7,"breakthrough")
	var y:float=director.light.camera_height
	cam.position=Vector3(11.,y+27.,120.)
	cam.look_at(Vector3(-72.,y+22.,-60.))
	await snap("02-sunward",17.7,"breakthrough")
	cam.position=Vector3(17.,y+66.,0.)
	cam.look_at(Vector3(120.,y-18.,-115.))
	await snap("03-basin",17.7,"breakthrough")
	game.queue_free()
	await wait(4)
	print("CLOUD_VIEW_PASS")
	quit()
