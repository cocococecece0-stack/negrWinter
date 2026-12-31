extends RefCounted
## Last pose only. Keep transforms and physics frozen, including traffic.
## Compare GPU submissions with each local override restored to its donor.
var view: Viewport
var pose: String

func sample(layer: String):
	var t:=Time.get_ticks_usec()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var elapsed:=Time.get_ticks_usec()-t
	var v:=Viewport.RENDER_INFO_TYPE_VISIBLE
	print("LAYER ",JSON.stringify({"pose":pose,"layer":layer,"draw_us":elapsed,
		"draws":view.get_render_info(v,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"prim":view.get_render_info(v,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"shadows":view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"vram":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}))

func toggle(lib,domain:String,on:bool):
	for id in lib.links:
		var n=instance_from_id(id)
		for pair in lib.links[id]:
			var item:Dictionary=lib.entries[pair[0]]
			if item.domain!=domain: continue
			var m:Material=item.mat if on else pair[2]
			if pair[1]<0: n.material_override=m
			else: n.set_surface_override_material(pair[1],m)

func measure(d,point:String,camera:Camera3D):
	view=camera.get_viewport()
	pose=point
	var fx=d.fx
	if point=="gate":
		fx.stop_all()
		fx.dust.hide()
		sample("no_cue")
		var end:Vector3=d.host.city.gates[0]+Vector3.UP*3.5
		var start:Vector3=camera.global_position+camera.global_basis*Vector3(-.65,-.37,-1.)
		for kind in fx.KIND:
			assert(d.cue(kind,start,end))
			fx.advance(.24,d)
			sample(kind)
			fx.stop_all()
		return
	var domains:={}
	for item in d.library.entries.values(): domains[item.domain]=true
	sample("all")
	if fx.dust.visible:
		fx.dust.hide()
		sample("without_particles")
		fx.dust.show()
	for domain in domains:
		toggle(d.library,domain,false)
		sample("without_"+domain)
		toggle(d.library,domain,true)
	sample("restored")
