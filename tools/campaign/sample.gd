extends "res://tools/campaign/journey.gd"
## Run the identical input trace and renderer workload at both revisions.
func draw_live(event: String):
	if event not in ["under","listen","beacon","peal","answer"]: return
	if event=="peal" and save.data.sequence!=1: return
	assert(RenderingServer.get_current_rendering_method()=="mobile")
	root.disable_3d=false
	var times := []
	for i in 8:
		var start = Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		if i>=3: times.append(Time.get_ticks_usec()-start)
	var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prim := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	var out := []
	assert(OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],out)==0)
	var rss := str(out[0]).strip_edges()
	print("LIVE ",event," ",RenderingServer.get_video_adapter_name()," draws=",draws," prim=",prim," vram_B=",vram," rss_KiB=",rss," pos=",p.global_position," us=",times)
	assert(draws>0 and prim>0)
	root.disable_3d=true
