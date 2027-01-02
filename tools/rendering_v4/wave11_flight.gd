extends "res://tools/rendering_v4/crossing.gd"
## Inherit real takeoff, descent and crossing assertions. Raster counters are
## sampled before the optional ablation readback. Never alter gameplay time.
var seen_stages:=0
func sample():
	super()
	if seen_stages==stages.size():return
	seen_stages=stages.size()
	var cam:=root.get_camera_3d()
	var d:MeshInstance3D=sky.sea.dome
	var l=sky.light
	var m:Dictionary=l.mix_state
	var info:={"view":"flight-"+str(stages.keys().back()),"eye":str(cam.global_position),"look":str(-cam.global_basis.z),
		"fov":cam.fov,"size":str(root.size),"scale":root.scaling_3d_scale,"msaa":root.msaa_3d,"key":str(m.sun),
		"hour":l.star_hour,"seed":l.source.seed_id,"tick":roundi(l.source.visual_tick*60.),"id":l.chosen,"zone":sky.zone,
		"method":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),
		"profile":sky.quality.resource_path,"hz":hz,"in_cloud":m.cloud,"above":m.above,
		"immersion":d.material_override.get_shader_parameter("immersion"),"near":cam.near,"far":cam.far,
		"visible":d.is_visible_in_tree() and bool(d.layers & cam.cull_mask),"energy":m.energy,"wind":str(l.wind)}
	if graph:
		var times:=[]
		for i in 4:
			var start:=Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			if i>0:times.append(Time.get_ticks_usec()-start)
		times.sort()
		info.sync_draw_us=times[1]
		info.draws=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		info.primitives=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		info.shadows=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		info.vram=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		info.texture=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
		if "--probe-dome" in OS.get_cmdline_user_args():
			var sky_on:=root.get_texture().get_image()
			var previous:=d.visible
			d.visible=false
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			var sky_off:=root.get_texture().get_image()
			info.dome_draws=info.draws-root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			info.proxy_offset=str(cam.global_position-d.global_position)
			d.visible=previous
			var changed:=0
			for y in range(0,sky_on.get_height()/3,4):
				for x in range(0,sky_on.get_width(),4):
					var v:=sky_on.get_pixel(x,y)-sky_off.get_pixel(x,y)
					if absf(v.r)+absf(v.g)+absf(v.b)>.03:changed+=1
			info.sky_changed=changed
			if "--require-dome" in OS.get_cmdline_user_args():
				check(info.dome_draws==1,"sky proxy submitted")
				if info.view in ["flight-in","flight-over"]:
					check(changed>100,"live sky responds during crossing")
			print("DOME ",info.view," visible=",info.visible," immersion=",info.immersion," points=",changed," draws=",info.dome_draws," lag=",info.proxy_offset)
	print("W11 ",JSON.stringify(info))
