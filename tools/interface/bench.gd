extends SceneTree
## Only the host's 3D pass is disabled. The independent atlas viewport
## keeps drawing. No texture readback, frame capture or artificial camera.
func _initialize(): call_deferred("_run")
func _run():
	root.disable_3d = true
	var game = load("res://native/morozov_destructible_demo.tscn").instantiate()
	game.sandbox_run = true
	root.add_child(game)
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.districts.signals = 255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_belfry":7},true)
	var hud = game.get_node("TouchControls").overlay
	for zone in [5,8,9,10]:
		assert(game.districts.travel(zone))
		for i in 4: await RenderingServer.frame_post_draw
		hud.sync()
		for lap in 2:
			var base := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
			var t := Time.get_ticks_usec()
			hud.open("ATLAS")
			var logic:=Time.get_ticks_usec()-t
			await RenderingServer.frame_post_draw
			var first := Time.get_ticks_usec()
			var cpu:=0
			if "atlas" in hud:
				cpu=hud.atlas.board.build_us
				assert(hud.atlas.board.world_3d!=game.get_world_3d())
			print("SETUP_US ",[zone,lap,logic,cpu])
			var calls := 0
			var tris := 0
			var mem := base
			for tick in 12:
				hud.map_center.x += 1.
				hud.queue_redraw()
				await RenderingServer.frame_post_draw
				calls = maxi(calls,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				tris = maxi(tris,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
				mem = maxi(mem,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
			print("ATLAS_BENCH ",[zone,lap,(first-t)*.001,(Time.get_ticks_usec()-first)/12000.,calls,tris,(mem-base)/1048576.])
			hud.close()
			for i in 4: await RenderingServer.frame_post_draw
			assert(hud.find_children("*","SubViewport",true,false).is_empty())
	game.free()
	print("ATLAS_BENCH_PASS")
	quit()
