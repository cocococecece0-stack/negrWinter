extends "res://tools/rendering_v4/route.gd"
## Frame and counters only. Both revisions use the same route script, without
## depending on a particular version of the renderer's diagnostic dictionary.
func emit_row(point:String,frame:int,state:String,hour:float,speed:=0.,sweep:=0.):
	if frame<0: return
	assert(live and arg("capture")!="")
	var t:=Time.get_ticks_usec()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var us:=Time.get_ticks_usec()-t
	var v:=Viewport.RENDER_INFO_TYPE_VISIBLE
	var draws:=root.get_render_info(v,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prim:=root.get_render_info(v,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var shadows:=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var img:=root.get_texture().get_image()
	assert(img and draws>0 and prim>0)
	var err:=img.save_jpg(arg("capture")+"/%s-%s-%d.jpg"%[point,state,frame],.94)
	assert(err==OK)
	print("PAIRED ",[point,state,hour,cam.global_position,-cam.global_basis.z,cam.fov,draws,prim,shadows,us,frame,speed,sweep])
