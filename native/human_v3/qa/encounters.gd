extends "res://tools/characters_v6/encounters.gd"
## Production meetings, including the original two USE touches and slot round trip.
## Only the optional lighting probe adds a temporary camera and an unshadowed key.

const QA_LAYER := 1<<19

func meet(who:String,offset:Vector3):
	var site:String=manager.life.Book.PEOPLE[who][2]
	var notify_view:SubViewport
	var before=p.life.citizens.live.get(site)
	var layers:=0
	if DisplayServer.get_name()!="headless" and is_instance_valid(before):
		# Inherited traversal disables the root renderer. Keep the actor's real
		# visibility notifier in a small viewport so its regular scheduler runs.
		layers=before.detector.layers
		before.detector.layers|=QA_LAYER
		notify_view=SubViewport.new()
		notify_view.size=Vector2i(12,12)
		notify_view.world_3d=before.get_world_3d()
		root.add_child(notify_view)
		var witness=Camera3D.new()
		witness.cull_mask=QA_LAYER
		witness.far=4.
		witness.environment=Environment.new()
		notify_view.add_child(witness)
		witness.global_position=before.global_position+Vector3(0,1.2,1.7)
		notify_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await super.meet(who,offset)
	if notify_view:
		notify_view.free()
		if is_instance_valid(before):before.detector.layers=layers
	var resident=p.life.citizens.live.get(site)
	if not is_instance_valid(resident):return
	var host=demo.get_node("MotionV2")
	var lead=host.body.actor
	var label:String=Appearance.PARTNERS[who][0]
	check(resident.current_lod!="mobile_far","near "+who)
	check(resident.garment.get_instance_shader_parameter(&"variation")==Vector4.ZERO,"named identity "+who)
	inspect_face(who,resident,label)
	inspect_face("courier",lead,"courier")
	var layer=lead.rig.get_node_or_null("FollowThrough")
	check(is_instance_valid(layer) and layer.samples>0,"courier visual layer "+who)
	if OS.get_cmdline_user_args().has("--lighting"):
		if DisplayServer.get_name()=="headless":
			check(false,"lighting requires a GPU renderer")
			return
		await lighting(who,resident)
		if who=="alina":
			if not p.shoulder.enabled:p.toggle_view()
			await ticks(15)
			await lighting("courier",lead)
			if p.shoulder.enabled:p.toggle_view()
			await ticks(6)

func inspect_face(label:String,actor,head:String):
	var mat=actor.garment.get_active_material(0)
	check(mat is ShaderMaterial,"wardrobe "+label)
	if not mat is ShaderMaterial:return
	check(mat.get_shader_parameter("close_page")==true,"live portrait "+label)
	for suffix in ["","_gl","_orm"]:
		var tex=mat.get_shader_parameter("portrait"+suffix)
		check(tex and tex.resource_path.ends_with("/dermis/"+head+suffix+".png")
			and tex.get_size()==Vector2(768,768),"atlas "+label+suffix)
	if label=="vera":check(mat.get_shader_parameter("iris_cell")==Vector2(1,0),"archivist eye")
	var rig:Skeleton3D=actor.rig
	for i in rig.get_bone_count():
		check(rig.get_bone_global_pose(i).is_finite(),label+" pose "+str(i))
	var views=framing(actor)
	print("CAMERA ",label," actor=",actor.global_position," from=",views[0]," at=",views[1]," fov=29 tier=",actor.current_lod,
		" action=",actor.acting.action," speaking=",actor.speaking)

func framing(actor) -> Array:
	var rig:Skeleton3D=actor.rig
	var k:=rig.find_bone("head")
	var face:=rig.global_transform*rig.get_bone_global_pose(k)*rig.get_bone_global_rest(k).affine_inverse()
	var aim:=face*Vector3(0,1.613,-.062)
	return [aim+face.basis.orthonormalized()*Vector3(.17,.015,-.69),aim]

func lighting(label:String,actor):
	# Hold the *existing* actor on the same frame while comparing the light.
	var held:=paused
	paused=true
	var view:=SubViewport.new()
	view.size=Vector2i(288,324)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.world_3d=actor.get_world_3d()
	root.add_child(view)
	var cam:=Camera3D.new()
	view.add_child(cam)
	cam.cull_mask=QA_LAYER
	var shown:={}
	for part in actor.rig.get_children():
		if part is MeshInstance3D:
			shown[part]=part.layers
			part.layers|=QA_LAYER
	cam.fov=29.
	cam.near=.035
	cam.far=3.5
	var pair=framing(actor)
	cam.look_at_from_position(pair[0],pair[1])
	cam.make_current()
	var key:=OmniLight3D.new()
	key.light_cull_mask=QA_LAYER
	key.layers=QA_LAYER
	key.omni_range=1.37
	key.light_energy=.85
	view.add_child(key)
	key.global_position=cam.global_position+cam.global_basis*Vector3(.22,.25,-.25)
	var values:Array[Color]=[]
	for tone in ["bad9ff","ffd3ac"]:
		key.light_color=Color(tone)
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var frame:=view.get_texture().get_image()
		var rgb:=Color(0,0,0,0)
		var count:=0
		for x in range(112,176,2):
			for y in range(122,202,2):
				rgb+=frame.get_pixel(x,y)
				count+=1
		rgb/=float(count)
		check(rgb.v>.025 and rgb.v<.998,"lit face "+label+" "+tone)
		values.append(rgb)
		print("LIGHT ",label," key=",tone," rgb=",rgb," calls=",view.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	check(values[0].b-values[0].r>values[1].b-values[1].r+.002,"warm/cool response "+label)
	for part in shown:part.layers=shown[part]
	view.free()
	paused=held

func _run():
	# One region per process is also supported on small software Vulkan workers.
	# Do not set partner metadata or load a standalone model for this path.
	var args=OS.get_cmdline_user_args()
	var region:=""
	for arg in args:
		if arg.begins_with("--region="):region=arg.get_slice("=",1)
	if region.is_empty():
		await super._run()
		return
	if not args.has("--life-test") or not args.has("--disposable") or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	await launch()
	manager=demo.causal.get_node("Neighborhood")
	if not demo.transit.opened:demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	match region:
		"alina":
			await meet(region,Vector3.FORWARD*1.55)
		"kira":
			check(city.travel(8),"travel A")
			city.chapter.visit(0)
			await ticks(18)
			p.position=city.chapter.walkers[11].global_position+Vector3(0,1,1.8)
			await ticks(14)
			await meet(region,Vector3.BACK*1.58)
		"mei":
			check(city.travel(9),"travel X")
			await spawn(Vector3(11980.,0,-298.3))
			await ticks(22)
			await meet(region,Vector3.FORWARD*1.52)
		"vera":
			check(city.travel(10),"travel N")
			await spawn(Vector3(16013.,0,78.))
			await ticks(22)
			await meet(region,Vector3.LEFT*1.59)
		_:
			quit(2)
			return
	print("CAST7_REGION ",region," checks=",checks," failures=",issues)
	quit(int(not issues.is_empty()))
