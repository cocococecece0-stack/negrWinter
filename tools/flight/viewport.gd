extends "res://tools/flight/pilot.gd"
## Inspect two real shots without taking pictures. Offscreen flight between
## observations is deliberate. These are workload counters, never a FPS test.
func meter(tag:String):
	root.disable_3d=false
	await frames(3)
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var mode:=Viewport.RENDER_INFO_TYPE_VISIBLE
	var shadow:=Viewport.RENDER_INFO_TYPE_SHADOW
	var draws:=root.get_render_info(mode,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var faces:=root.get_render_info(mode,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var casters:=root.get_render_info(shadow,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var bytes:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	var cam:=root.get_camera_3d()
	print("VIEW ",tag," tier=",motion.body.tier," size=",root.size," scale=",root.scaling_3d_scale,
		" player=",at()," camera=",cam.global_position," fov=",cam.fov," calls=",draws,
		" prim=",faces," shadow_prim=",casters," video_bytes=",bytes)
	check(draws>0 and faces>0 and air() and cam.is_current(),"live view")
	root.disable_3d=true

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	assert(DisplayServer.get_name()!="headless")
	await prepare()
	key(KEY_V,true)
	key(KEY_V,false)
	key(KEY_SPACE,true)
	await hold(2.6)
	key(KEY_SPACE,false)
	await hold(1.5)
	await meter("glide")
	key(KEY_D,true)
	await frames(11)
	await meter("bank")
	key(KEY_D,false)
	await finish()
