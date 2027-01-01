extends "res://tools/flight/pilot.gd"
## The stock pilot's 5.25 s climb can finish below the underside.
## Hold real ascent input until the camera clears it, then request landing.
var sky
var receiver
var peak_cloud:=0.
var top_y:=-INF
var top_factor:=0.
func panels()->int:
	var refs:=0
	for rec in sky.library.entries.values():
		if rec.domain=="membrane":refs+=rec.refs
	return refs

func event(outside:bool):
	print("PASSAGE up=",outside," region=",sky.zone," camera_y=",sky.view().global_position.y,
		" level=",sky.light.camera_height," above=",sky.light.mix_state.above,
		" audio=",receiver.high if is_instance_valid(receiver) else null)
	if is_instance_valid(receiver):check(receiver.high==outside,"audio receiver")

var woven:=0
var stages:={}
var graph:=false

func sample():
	super()
	var env:Dictionary=sky.light.mix_state
	var cam:=root.get_camera_3d()
	var height:float=cam.global_position.y-sky.light.camera_height
	peak_cloud=maxf(peak_cloud,env.cloud)
	top_y=maxf(top_y,height)
	top_factor=maxf(top_factor,env.above)
	var stage:=""
	if height< -26. and stages.is_empty():stage="below"
	if env.cloud>.98 and not stages.has("over"):stage="in"
	if height>30. and env.above>.99:stage="over"
	if not air() and stages.has("over"):stage="back"
	if stage=="" or stages.has(stage):return
	stages[stage]=true
	var audio_high=receiver.high if is_instance_valid(receiver) else null
	print("CROSS ",stage," pos=",cam.global_position," above=",env.above," extinction=",env.cloud,
		" lift=",height," key=",env.energy," audio=",audio_high," sails=",panels())
	if audio_high!=null and stage in ["over","back"]:
		check(audio_high==(stage=="over"),"sound layer")
	if graph:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		print("RENDER ",stage," draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" prim=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		for arg_text in OS.get_cmdline_user_args():
			if arg_text.begins_with("--capture="):
				assert(root.get_texture().get_image().save_png(arg_text.trim_prefix("--capture=")+"/flight-"+stage+".png")==OK)

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	graph=DisplayServer.get_name()!="headless" and "--watch" in OS.get_cmdline_user_args()
	if graph:RenderingServer.render_loop_enabled=false
	await prepare()
	sky=game.get_node("RenderV4")
	for link in sky.cloud_layer_crossed.get_connections():
		var cb:Callable=link.callable
		if cb.get_method()==&"cloud_layer_crossed":receiver=cb.get_object()
	sky.cloud_layer_crossed.connect(event)
	launch()
	key(KEY_SPACE,true)
	for i in 14*hz:
		await process_frame
		sample()
		if top_y>42.:break
	key(KEY_SPACE,false)
	await hold(.72)
	woven=panels()
	check(motion.body.wings.visible,"live wing rig")
	if "--donor" not in OS.get_cmdline_user_args():check(woven==3,"three rig panels")
	check(motion.last_capture.get("camera_owner")=="flight","live flight camera")
	check(top_factor>.99 and peak_cloud>.97 and top_y>=30.,"clear cloud layer")
	await land()
	check(crossings==[true,false],"crossing count")
	check(stages.size()==4,"visible stages")
	print("DECK_PEAK ",peak_cloud," above=",top_factor," clearance=",top_y," sail_refs=",woven," audio_link=",is_instance_valid(receiver))
	await finish()
