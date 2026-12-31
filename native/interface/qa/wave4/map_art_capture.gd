extends "res://tools/interface/journey.gd"
var out:=OS.get_environment("OUT")
func shot(label:String):
	await frames(3)
	for i in 3:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		await frames(1)
	var img:=root.get_texture().get_image()
	assert(img and img.save_jpg(out+"/"+label+".jpg",.95)==OK)
	var m=hub.preview
	assert(m.board!=null and not m.board.fallback)
	if label in ["overview","fit"]:
		assert(m.board.count>10000 and m.board.groves and m.board.groves.visible and m.board.groves.multimesh.instance_count==8368)
	if label=="city3":
		assert(m.board.noctis_shell.visible and m.board.basin.visible)

	print("MAP_ART_FRAME ",label," m=",hub.map_range," center=",hub.map_center," yaw=",m.board.yaw," pitch=",m.board.pitch," count=",m.board.count," fallback=",m.board.fallback)
func run():
	assert("--disposable" in OS.get_cmdline_user_args() and "--interactive" in OS.get_cmdline_user_args())
	assert(not out.is_empty() and DirAccess.dir_exists_absolute(out) and DisplayServer.get_name()!="headless")
	root.disable_3d=true
	await boot()
	await press("world")
	await shot("overview")
	for i in [0,1,2,3]:
		hub.preview.choose(hub,"CITY"+str(i))
		hub.queue_redraw()
		await shot("city"+str(i))
	hub.preview.choose(hub,"FIT")
	hub.queue_redraw()
	await shot("fit")
	# Cutaway and accessibility modes must never obscure the live diagram.
	var a=hub.preview
	a.choose(hub,"CITY3")
	a.deck=32
	hub.queue_redraw()
	await shot("floor")
	assert(not a.board.noctis_shell.visible)
	a.choose(hub,"FIT")
	a.board.flat=true
	hub.queue_redraw()
	await shot("flat")
	assert(not a.board.noctis_shell.visible and not a.board.groves.visible)
	print("MAP_ART_CAPTURE_PASS")
	quit()
