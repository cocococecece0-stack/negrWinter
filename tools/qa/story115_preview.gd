extends "res://tools/campaign/journey.gd"
func draw_live(event: String):
	if event not in ["spool","under","breach","passenger","listen","beacon","peal","answer"]: return
	if event=="peal" and save.data.sequence!=1: return
	assert(RenderingServer.get_current_rendering_method()=="mobile")
	root.disable_3d=false
	for i in 4:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	var img := root.get_texture().get_image()
	var name := event+".jpg"
	var dest:=OS.get_environment("QA_DIR").path_join(name)
	assert(img.save_jpg(dest,.95)==OK)
	print("CAPTURE ",name," ",img.get_size()," at ",p.global_position)
	root.disable_3d=true
