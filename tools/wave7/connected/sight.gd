extends SceneTree
func _initialize():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func run():
	root.disable_3d=true
	seed(7364)
	if DisplayServer.get_name()=="headless":root.size=Vector2i(960,444)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	var g=current_scene
	g.ui.toggle("")
	g.music.stop()
	var c=g.car
	g.hero.position=c.to_global(Vector3(-2.35,0,c.spec.seat.z-.064))
	g.command(KEY_E)
	for i in 88:await physics_frame
	assert(c.occupied and not c.swinging and c.spec.key=="pacific")
	if not c.cockpit:g.command(KEY_C)
	for i in 54: await physics_frame
	var view:=root.get_camera_3d()
	print("EYE ",c.to_local(view.global_position)," FOV ",view.fov," wheel=",c.coach.parts.Steer.get_aabb()," current=",view)
	assert(view.global_position.distance_to(c.to_global(c.spec.eye))<.025 and view.fov==60.)
	inspect(g,c,view)
	if DisplayServer.get_name()=="headless":
		unload_current_scene()
		for i in 8:await process_frame
		print("OPTICS_PASS")
		quit()
		return
	root.disable_3d=false
	for i in 2:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		await process_frame
	var frame=root.get_texture().get_image()
	assert(frame and not frame.is_empty())
	assert(frame.save_png("user://sight.png")==OK)
	print("SIGHT_PASS ",frame.get_size())
	if "--album" in OS.get_cmdline_user_args():
		var hub=g.ui.hub
		hub.open("phone")
		for i in 3:await process_frame
		var phone=hub.surface
		phone.activate("app/gallery")
		for i in 3:await process_frame
		phone.activate("lens")
		for i in 5:await process_frame
		assert(phone.active=="lens" and phone.lens.view==root.get_camera_3d())
		var before:int=phone.album.files.size()
		phone.activate("shoot")
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		for i in 4:await process_frame
		assert(phone.active=="gallery" and phone.album.files.size()==before+1 and root.get_camera_3d()==view)
		var tags:Dictionary=phone.album.metadata(phone.album.files[0])
		assert(tags.free_camera and not tags.evidence)
		hub.close()
		hub.open("people")
		for i in 4:await process_frame
		var journal=hub.surface.journal
		assert(journal.photo_texture and journal.photo_texture.get_size()==Vector2(512,288))
		print("PHOTO_BRIDGE_PASS slot=",hub.surface.ports.scope.slot," size=",journal.photo_texture.get_size()," weather=",tags.weather)
		hub.close()
	unload_current_scene()
	for i in 7: await process_frame
	quit()

func inspect(g,c,cam):
	var unit=c.coach
	var motion=g.get_node("MotionV2")
	var meshes:={}
	for id in ["Coach","Trim","Panes","Steer"]:meshes[id]=unit.parts[id].generate_triangle_mesh()
	var size:=root.get_visible_rect().size
	var origin:Vector3=c.to_local(cam.global_position)
	var grips:=[]
	for grip in motion.driver.grips:grips.append(cam.unproject_position(c.to_global(grip))/size)
	print("GRIPS ratios=",grips," err_m=",motion.driver.error," actor_mode=",motion.body.last_mode)
	var pane:TriangleMesh=meshes.Panes
	assert(grips.size()==2 and motion.driver.error<.002)
	assert(grips[0].x<.5 and grips[1].x>.5)
	assert(minf(grips[0].y,grips[1].y)>.85)
	var eye:Vector3=origin
	var clear:=0
	var glass:=0
	var blocked:={}
	for i in 50:
		for j in 28:
			var uv:=Vector2((i+.5)/50.,(j+.5)/28.)
			var dir:Vector3=c.global_basis.inverse()*cam.project_ray_normal(uv*size)
			var tip:=eye+dir*1.9
			var hit:String=""
			for id in ["Steer","Trim","Coach"]:
				var tx:Transform3D=c.column.transform.affine_inverse() if id=="Steer" else Transform3D.IDENTITY
				if meshes[id].intersect_segment(tx*eye,tx*tip):
					hit=id
					break
			if hit!="":blocked[hit]=blocked.get(hit,0)+1
			else:
				clear+=1
				if pane.intersect_segment(eye,tip):glass+=1
	var point:Vector3=pane.intersect_segment(eye,eye+Vector3.FORWARD*3.).get("position",Vector3.ZERO)
	print("APERTURE eye=",eye," glass=",glass," unobstructed=",clear," blocks=",blocked," forward_mm=",roundi(1000*eye.distance_to(point)))
	assert(point!=Vector3.ZERO and eye.distance_to(point)>.50)
	if "--baseline" not in OS.get_cmdline_user_args():
		assert(clear>=660 and glass>=460 and blocked.get("Steer",0)<78)
