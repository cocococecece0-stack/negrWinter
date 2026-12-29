extends "res://tools/playability/cases.gd"
func run():
	root.disable_3d=true
	assert(OS.get_environment("SOURCE") in ["PR92","PR99"])
	assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
	await frames(7)
	demo=current_scene
	assert(demo.world.progress.legacy_proof==OS.get_environment("SOURCE"))
	assert(demo.mission.stage==1)
	pad=demo.get_node("TouchControls")
	hud=pad.overlay
	await tap(hud.size*pad.ACTIONS.ATLAS)
	assert(paused and hud.atlas)
	await button("CLOSE")
	assert(not paused and demo.world.save_world())
	assert(reload_current_scene()==OK)
	await frames(8)
	assert(current_scene.mission.stage==1 and current_scene.world.progress.legacy_proof==OS.get_environment("SOURCE"))
	print("LEGACY_PASS ",OS.get_environment("SOURCE"))
	quit()
