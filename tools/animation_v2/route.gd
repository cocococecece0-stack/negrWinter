extends SceneTree
## Instrument main.tscn, never replace its cameras, sky or actors.
var out:=OS.get_environment("NW_FRAMES")
var args:=OS.get_cmdline_user_args()
var baseline:=args.has("--baseline")
var clip:=args.has("--clip")
var stamp:=0
var next:=0
var samples:=[]
func _initialize():
	assert(args.has("--disposable") and out and not FileAccess.file_exists("user://tide.cfg"))
	assert(DisplayServer.get_name()!="headless")
	call_deferred("run")

func frame(label:String):
	await RenderingServer.frame_post_draw
	var v:=root
	var now:=Time.get_ticks_usec()
	if stamp:samples.append(now-stamp)
	stamp=now
	var file:="frame%04d"%next if clip else label
	if (clip or label!="") and not args.has("--counts"):
		assert(v.get_texture().get_image().save_jpg(out+"/"+file+".jpg",.93)==OK)
	if label!="":
		samples.sort()
		print("VIEW ",label," ",v.get_texture().get_size()," camera=",v.get_camera_3d().global_position,
			" draws=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" tris+lines=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			" nodes=",get_node_count()," textures=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
			" video=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
			" static=",OS.get_static_memory_usage()," wall_us_p50=",samples[samples.size()/2] if samples else 0,
			" physics_ms=",Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
		samples.clear()
	next+=1

func run():
	print("RENDER ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method())
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	for i in 4:await process_frame
	var g=current_scene
	if g.ui.hub.visible:g.ui.hub.choose("resume")
	if g.ui.menu!="":g.ui.toggle("")
	for i in 3:await frame("")
	await frame("start")
	if not args.has("--probe"):
		var rate:=8
		for i in rate*20:
			var label:=""
			if i==rate:g.command(KEY_E)
			if i==rate*3:
				assert(g.car.occupied)
				g.command(KEY_C)
			if i==rate*4:label="cockpit"
			if i==rate*5:
				g.command(KEY_P)
				g.command(KEY_P)
			if i==rate*6:label="storm"
			if i==rate*7:g.command(KEY_C)
			if i==rate*8:label="exterior"
			if i==rate*9:g.command(KEY_E)
			if i==rate*11:
				assert(not g.car.occupied)
				g.command(KEY_V)
			if i==rate*12:label="flight"
			if i==rate*13:g.ui.touch.pad=Vector2.UP
			if i==rate*15:
				g.ui.touch.pad=Vector2.ZERO
				g.command(KEY_V)
			if i==rate*18:label="land"
			await frame(label)
	print("ROUTE_DONE ",next)
	g.music.stop()
	OS.delay_msec(125)
	g.queue_free()
	for i in 5:await process_frame
	quit()
