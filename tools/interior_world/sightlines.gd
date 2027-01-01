extends "res://tools/interior_world/qualification.gd"
## Optional capture through the running Field camera. No second scene or render
## texture. Reuse this exact script on the donor with an absolute --script path.
func view(label:String,frame:Transform3D,eye:Vector3,target:Vector3):
	var camera:Camera3D=p.camera
	var prior:=camera.global_transform
	check(camera==root.get_camera_3d(),"game camera "+label)
	camera.global_transform=Transform3D(Basis.IDENTITY,frame*eye).looking_at(frame*target)
	camera.reset_physics_interpolation()
	# Called between physics ticks. Flush the same camera's pending transform
	# before a synchronous draw so the GPU cannot use the previous door aim.
	camera.force_update_transform()
	var air=demo.get_node("Climate")
	print("VIEW ",label," zone=",stream.zone," size=",root.size," fov=",camera.fov," eye=",eye," local_target=",target," transform=",camera.global_transform," clock=",air.clock.seconds," rain=",air.rainfall," snow=",air.snowfall," cloud=",air.state.cloud)
	if folder!="":
		var elapsed:=[]
		for i in 2:
			var t:=Time.get_ticks_usec()
			RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.get_camera_transform())
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			elapsed.append(Time.get_ticks_usec()-t)
		var img:=root.get_texture().get_image()
		check(img and not img.is_empty() and img.save_png(folder.path_join(label+".png"))==OK,"write "+label)
		print("DRAW ",label," visible_calls=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," visible_tri=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," video=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)," static=",OS.get_static_memory_usage()," us=",elapsed)
	camera.global_transform=prior
	camera.reset_physics_interpolation()
	camera.force_update_transform()

func shop_and_flats():
	for key in ["shop","flat02","flat01"]:
		var origin:Vector3=await street(key)
		var frame:=Transform3D(Basis.IDENTITY,origin)
		if key=="shop":
			view("bakery",frame,Vector3(.01,1.55,2.296),Vector3(-1.35,1.20,-2.48))
			await go(origin+Vector3(-2.864,0,2.228))
			await use_at(origin+Coffee.SWITCH)
			check(stream.espresso.filled and stream.espresso.pour.visible,"espresso pour")
			view("espresso",frame,Vector3(-2.864,1.55,2.228),Coffee.SWITCH)
			await go(origin+Vector3(0,0,2.261))
		else:
			view(key,frame,Vector3(.01,1.55,2.296),Vector3(.27,.96,-1.25))
		if key=="flat01":
			await go(origin+Vector3(0,0,1.1))
			await go(origin+Vector3(1.8,0,1.1))
			await go(origin+Vector3(1.89,0,2.722))
			await use_at(stream.active.to_global(A.entrance("panel")+Vector3(0,1.38,.12)))
			await ticks(19)
			check(stream.zone=="home/panel","panel")
			if stream.zone!="home/panel": return
			var r=stream.active
			roof(r)
			view("panel",r.global_transform,Vector3(2.58,1.55,6.04),Vector3(.665,.89,1.114))
			await leave_home(r,"morozov/flat01")
			await go(origin+Vector3(1.8,0,1.1))
			await go(origin+Vector3(0,0,1.1))
		await go(origin+Vector3(0,0,4.66))
		check(not stream.inside,"outside "+key)

func bath(r):
	await go(r.to_global(Vector3(3.57,0,5.25)))
	await go(r.to_global(Vector3(3.81,0,4.15)))
	await go(r.to_global(Vector3(3.62,0,1.64)))
	await use_at(r.to_global(r.point(4)))
	await use_at(r.to_global(r.point(2)))
	await ticks(26)
	await go(r.to_global(Vector3(5.72,0,1.608)))
	await use_at(r.to_global(r.point(3)))
	check(r.running.visible and r.lever.rotation.z>.5 and r.strip.visible,"mixer, water, trim")
	view("bath",r.global_transform,Vector3(5.72,1.55,1.608),Vector3(6.18,1.24,3.01))
	await go(r.to_global(Vector3(3.62,0,1.64)))
	await go(r.to_global(Vector3(3.81,0,4.15)))
	await go(r.to_global(Vector3(3.57,0,5.25)))
	await go(r.to_global(Vector3(2.58,0,6.04)))

# Rendering on a CPU may take minutes on the first shader compilation.
# Only wait longer in explicit capture mode, never change BootShell's deadline.
func until(condition:Callable)->bool:
	if folder=="": return await super.until(condition)
	var deadline:=Time.get_ticks_msec()+340000
	while Time.get_ticks_msec()<deadline:
		if condition.call(): return true
		OS.delay_msec(2)
		await process_frame
	return false

func paint_boot():
	if current_scene and current_scene.name=="BootShell" and not current_scene.painted:
		RenderingServer.force_draw(false)
	elif current_scene and current_scene.scene_file_path=="res://native/main.tscn" and Engine.get_process_frames()%6==0:
		RenderingServer.force_draw(false)

func _run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	seed(16407)
	print("START ",Engine.get_version_info().string," renderer=",RenderingServer.get_current_rendering_method()," device=",RenderingServer.get_video_adapter_name()," build=",OS.get_environment("BUILD_SHA"))
	if folder!="": process_frame.connect(paint_boot)
	if not await launch_field(true):
		quit(1)
		return
	if folder!="": process_frame.disconnect(paint_boot)
	await unlock_for_route()
	await shop_and_flats()
	for id in ["bay","canal","attic"]:
		var landing:String=A.DOORS.find_key(id)
		if not await visit_home(id):
			quit(1)
			return
		var r=stream.active
		if id=="bay": await bath(r)
		elif id=="canal":
			view("canal",r.global_transform,Vector3(2.58,1.55,6.04),Vector3(1.26,1.,.06))
			await go(r.to_global(Vector3(3.57,0,5.25)))
			await go(r.to_global(Vector3(3.81,0,4.15)))
			await go(r.to_global(Vector3(3.75,0,2.53)))
			await go(r.to_global(Vector3(2.87,0,1.18)))
			view("exit",r.global_transform,Vector3(2.87,1.55,1.18),Vector3(2.48,1.09,6.88))
			for v in [Vector3(3.75,0,2.53),Vector3(3.81,0,4.15),Vector3(3.57,0,5.25),Vector3(2.58,0,6.04)]: await go(r.to_global(v))
		else:
			view("attic",r.global_transform,Vector3(2.58,1.55,6.04),Vector3(1.78,1.86,.07))
			view("anchors",r.global_transform,Vector3(2.58,1.55,6.04),Vector3(6.95,1.77,2.55))
		await leave_home(r,landing)
	print("SIGHTLINES checks=",checks," issues=",issues)
	quit(int(not issues.is_empty()))
