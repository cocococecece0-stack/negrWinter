extends SceneTree
## Offline generation from the same GLBs and skin resolver as MotionV2.
## Each tile includes only meshes belonging to that catalog entry.
const Skins=preload("res://assets/skins/v4/catalog.tres")
const Order=["frost","harbor","monsoon","vesper","aviator","visor0","visor1","gloves0","gloves1","pack0","pack1","scarf0","scarf1","lower"]
const W=192
const H=144

func _initialize():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func run():
	var studio:=SubViewport.new()
	studio.own_world_3d=true
	studio.size=Vector2i(W*2,H*2)
	studio.transparent_bg=true
	studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(studio)
	var shot:=Camera3D.new()
	shot.environment=Environment.new()
	shot.environment.background_mode=Environment.BG_COLOR
	shot.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	shot.environment.ambient_light_color=Color("d7e2f2")
	shot.environment.ambient_light_energy=.8
	studio.add_child(shot)
	for i in 2:
		var light:=DirectionalLight3D.new()
		studio.add_child(light)
		light.rotation_degrees=Vector3(-32.,-143. if i==0 else 48.,0.)
		light.light_color=Color("ffe6c4") if i==0 else Color("c2dcff")
		light.light_energy=2.2 if i==0 else 3.
	var sheet:=Image.create(W*5,H*3,false,Image.FORMAT_RGBA8)
	for ix in Order.size():
		var key:String=Order[ix]
		var is_cut:bool=Skins.outfits.has(key)
		var part:=key.left(-1)
		var changes:={}
		if part in Skins.SLOTS:changes[part]=key
		var actor:=Skins.courier(key if is_cut else "frost","mobile",changes)
		studio.add_child(actor)
		var keep:Array=["Jacket","Cuffs","Tailoring"] if is_cut else {"pack":["Pack"],"scarf":["KnitLoop","ScarfCloth"],"visor":["FlightShield"],"gloves":["Gloves","Fasteners"]}.get(part,["Downward"])
		var box:=AABB()
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			mesh.visible=mesh.name in keep
			if mesh.visible:
				var bounds:AABB=mesh.global_transform*mesh.get_aabb()
				box=box.merge(bounds) if box.has_volume() else bounds
		assert(box.has_volume())
		var at:=box.get_center()
		var height:=maxf(box.size.y,box.size.x*.75)*1.19
		if key=="lower":
			at.y=box.position.y+.127
			height=.39
		shot.set_orthogonal(height,.01,30.)
		shot.position=at+Vector3(-.78,.44,3. if part=="pack" else -3.)
		shot.look_at(at)
		for j in 2:await RenderingServer.frame_post_draw
		var image:=studio.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(W,H,Image.INTERPOLATE_LANCZOS)
		assert(image.get_used_rect().has_area())
		sheet.blit_rect(image,Rect2i(0,0,W,H),Vector2i((ix%5)*W,(ix/5)*H))
		print("TILE ",key," ",image.get_used_rect())
		actor.free()
	assert(sheet.save_webp("user://catalog.webp",true,.93)==OK)
	print("TILES_PASS ",Order.size())
	studio.queue_free()
	await process_frame
	quit()
