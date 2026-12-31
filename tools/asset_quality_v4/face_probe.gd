extends SceneTree
const Walker=preload("res://native/aurelia_walker.gd")
const Looks=preload("res://native/actors/looks.gd")
var camera:=Camera3D.new()
var group:=Node3D.new()
var out:String
func _initialize():call_deferred("run")
func run():
	out=OS.get_environment("NW_CHAR_MEDIA")
	if out.is_empty() or not OS.get_cmdline_user_args().has("--character-fixture"): quit(2);return
	var world:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("303e4d")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("c1d3e3")
	e.ambient_light_energy=.3
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.environment=e
	root.add_child(world)
	var sunlight:=DirectionalLight3D.new()
	sunlight.rotation_degrees=Vector3(-26,143,0)
	sunlight.light_energy=1.2
	sunlight.light_color=Color("fff2dd")
	sunlight.shadow_enabled=true
	root.add_child(sunlight)
	var back:=DirectionalLight3D.new()
	back.rotation_degrees=Vector3(-24,-28,0)
	back.light_energy=.86
	back.light_color=Color("abbcda")
	root.add_child(back)
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(20,20)
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("465563")
	material.roughness=.91
	ground.material_override=material
	root.add_child(ground)
	root.add_child(group)
	root.add_child(camera)
	camera.near=.032
	camera.current=true
	for spec in [["alina","Winter",0,false],["courier","Winter",16,true],["market","Guild",1,false]]:
		var actor:=Walker.new()
		actor.is_player=spec[3]
		if spec[0]=="alina": actor.set_meta(&"partner_id","alina")
		group.add_child(actor)
		actor.setup(Color.WHITE,spec[2],spec[1])
		actor.set_process(false)
		if actor.is_player:
			assert(Looks.transfer(actor,Looks.Catalog.courier("frost","mobile"),"Portrait"))
			actor.current_lod="mobile"
		actor._lod("mobile",false)
		if actor.is_player:
			assert(Looks.transfer(actor,Looks.Catalog.courier("frost","mobile"),"Portrait"))
		actor.scale=Vector3.ONE
		actor.clock=.41
		camera.fov=35.
		camera.look_at_from_position(Vector3(.19,1.39,-2.27),Vector3(0,1.21,0))
		actor._apply(.016)
		await snap(str(spec[0])+"-half")
		if not actor.is_player:
			camera.fov=19.
			camera.look_at_from_position(Vector3(.04,1.61,-1.08),Vector3(0,1.59,0))
			var seed:int=actor.acting.index+actor.person_id*17
			var period:=3.13+.29*posmod(seed,9)
			actor.acting.action=&"talk"
			actor.speaking=false
			actor.engaged=false
			actor.acting.elapsed=fposmod(.73-.541*seed-1.2,period)
			actor.face.sample(actor,1.08,Vector3(.04,1.61,-1.08))
			await snap(str(spec[0])+"-face")
			actor.acting.elapsed=fposmod(.08-.541*seed-1.2,period)
			actor.face.sample(actor,1.08,Vector3(.04,1.61,-1.08))
			for part in actor.rig.get_children():
				if part is MeshInstance3D and part.find_blend_shape_by_name("Blink")>=0: print("BLINK_RENDER ",spec[0]," ",part.name," ",part.get_blend_shape_value(part.find_blend_shape_by_name("Blink")))
			await snap(str(spec[0])+"-blink")
		actor.queue_free()
		await process_frame
	quit()
func snap(label:String):
	for i in 3: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img and not img.is_empty())
	print("REAL_FRAME ",label," ",img.get_size())
	img.save_png(out+"/"+label+".png")
