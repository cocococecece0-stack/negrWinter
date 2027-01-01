extends "res://tools/animation_v2/street.gd"
## Disposable real BootShell -> Atlas -> Field. Warp only to the start of each
## repeatable course. Measure posed ankles, including the edges of foot lock.
var graphical:=DisplayServer.get_name()!="headless"
var started:=Time.get_ticks_usec()
var last_tick:=0
var worst_tick:=0

func stamp(label:String):
	var out:=[]
	if OS.get_name()=="Linux": OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],out)
	print("S4_STAGE ",label," elapsed_ms=",(Time.get_ticks_usec()-started)/1000,
		" rss_kib=",str(out[0]).strip_edges() if out else "?", " static=",OS.get_static_memory_usage(),
		" peak=",OS.get_static_memory_peak_usage()," nodes=",get_node_count()," longest_interval_us=",worst_tick)
	worst_tick=0

func until(test:Callable):
	for i in 3600:
		if test.call():return true
		if graphical and i%12==0: RenderingServer.force_draw(false)
		OS.delay_msec(1)
		await process_frame
		var now:=Time.get_ticks_usec()
		if last_tick:worst_tick=maxi(worst_tick,now-last_tick)
		last_tick=now
	return false

func raster(label:String):
	if not graphical:return
	for i in 3:
		RenderingServer.force_draw(false)
		await process_frame
	var cam=root.get_camera_3d()
	print("S4_DRAW ",label," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" prim=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		" tex=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		" view=",cam.global_transform," fov=",cam.fov)

func measured(label:String,n:int,rate:=0.):
	var rig:Skeleton3D=v.body.actor.rig
	var before:=[Vector3.INF,Vector3.INF]
	var pins:=[Vector3.INF,Vector3.INF]
	var slips:=[]
	var steps:=[]
	var speeds:=[]
	var cpu:=[]
	var from:Vector3=p.position
	for j in n:
		if rate:p.rotate_y(rate/hz)
		await sample(1)
		cpu.append(v.usec)
		for i in 2:
			var pin:Vector3=v.motion.feet.pins[i]
			var point:Vector3=rig.global_transform*rig.get_bone_global_pose(v.body.mapped[5+3*i]).origin
			assert(point.is_finite())
			if before[i].is_finite():
				var travel:Vector3=point-before[i]
				speeds.append(travel.length()*hz)
				if pin.is_finite():
					if pin==pins[i]:slips.append(travel.slide(Vector3.UP).length())
					else: steps.append(travel.length())
			before[i]=point
			pins[i]=pin
	for a in [cpu,slips,steps,speeds]: a.sort()
	print("S4_MOTION ",hz," ",label," ticks=",n," metres=",from.distance_to(p.position),
		" cpu_us=",cpu[n/2],"/",cpu[int(.95*n)],"/",cpu.back(),
		" samples=",slips.size(),"/",steps.size()," locked_max_m=",slips.back() if slips else 0.,
		" plant_max_m=",steps.back() if steps else 0.," ankle_mps95_max=",speeds[int(.95*speeds.size())],"/",speeds.back())
	if "--qualify" in args:
		if label in ["walk","stair"]:
			assert(slips.size()>hz/3 and not steps.is_empty())
			assert(steps.back()<.075 and speeds.back()<9.)
		if label=="turn":
			assert(steps.size()>=3 and slips.size()>=hz-2 and speeds.back()<3.)
	if label=="walk":
		assert(from.distance_to(p.position)>3. and slips.size()>hz/3 and not steps.is_empty())
		assert(slips.back()<.04)

func run():
	assert("--disposable" in args and "--title-menu" in args and OS.get_environment("XDG_DATA_HOME").contains("campaign-w4-fixture-"))
	if graphical:RenderingServer.render_loop_enabled=false
	root.disable_3d=true
	var resume:bool="--resume" in args
	stamp("start")
	assert(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK)
	assert(await until(func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU))
	var front=current_scene.front
	assert(front.active_record.state==("ok" if resume else "empty"))
	if resume:front.choose("continue")
	else:
		front.choose("new")
		front.choose("confirm")
	assert(await until(func():return current_scene and (current_scene.has_node("Mission") or (current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu==""))))
	stamp("playable")
	if not current_scene.has_node("Mission"):
		await ticks(10)
		current_scene.command(KEY_M)
		assert(current_scene.ui.menu=="map")
		current_scene.command(KEY_8)
	assert(await until(func():return current_scene and current_scene.has_node("Mission") and is_instance_valid(current_scene.player)))
	await ticks(hz)
	game=current_scene
	v=game.get_node("MotionV2")
	p=game.player
	pad=game.get_node("TouchControls")
	HUD=root.get_visible_rect().size
	tap_center=pad.stick_center(HUD)
	assert(not game.world.transient and pad.enabled and not paused)
	stamp("field")
	print("S4_RIG ",v.body.actor.rig.get_bone_count()," map=",v.body.mapped," parts=",v.body.parts.size()," tier=",v.body.tier)
	root.disable_3d=not graphical
	await place(Vector3(0,1.1,19),PI)
	if not p.shoulder.enabled:p.toggle_view()
	await ticks(hz/2)
	print("S4_VIEW ",p.shoulder.enabled," ",v.body.last_mode," ",p.shoulder.visible," ",v.body.lower.visible," ",pad.touches.size())
	await raster("third")
	await measured("idle",hz*2)
	stick(Vector2(0,-.41))
	await measured("walk",int(hz*2.75))
	touch(1,tap_center,false)
	await measured("stop",hz)
	await measured("turn",hz,PI)
	stick(Vector2.UP)
	await measured("run",hz)
	touch(1,tap_center,false)
	if p.shoulder.enabled:p.toggle_view()
	await place(Vector3(-1.1,1.09,2.54))
	stick(Vector2(0,.49))
	await measured("stair",int(hz*2.18))
	touch(1,tap_center,false)
	await ticks(hz)
	await raster("landing")
	stamp("end")
	assert(game.world.save_world())
	game.queue_free()
	await ticks(12)
	print("WAVE9_SLOT4_MOTION_PASS ",hz," resume=",resume," states=",states)
	quit()
