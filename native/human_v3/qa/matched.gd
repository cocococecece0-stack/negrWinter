extends SceneTree
## Fixed photographic comparison of the game's clothed cast, not a world test.
## May be passed by absolute path to another checkout. Only exports QA pixels
## into a caller-supplied folder outside the project.
const LOOKS := ["courier","north12","gallery","dispatch","archive"]
const POV := [0.,.73,1.5707963]
const TONES := ["bad9ff","ffd3ac"]
const COUNTERS := Viewport.RENDER_INFO_TYPE_VISIBLE
var counter := 0

func _initialize():
	call_deferred("shoot")

func shoot():
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or DisplayServer.get_name()=="headless" or not args[0].is_absolute_path() or args[0].begins_with(ProjectSettings.globalize_path("res://")):
		quit(2)
		return
	var stage: String = args[0]
	var tier: String = args[1]
	if DirAccess.make_dir_recursive_absolute(stage)!=OK or tier not in ["mobile","pc","far"]:
		quit(2)
		return
	var registry=load("res://assets/skins/v4/catalog.tres")
	var room := WorldEnvironment.new()
	var env := Environment.new()
	room.environment=env
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("40494e")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e4eaf5")
	env.ambient_light_energy=.58
	root.add_child(room)
	var key := DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-31,148,0)
	key.light_energy=1.6
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-24,-39,0)
	rim.light_energy=.61
	rim.light_color=Color("c8d9ec")
	root.add_child(rim)
	var cam:=Camera3D.new()
	cam.fov=28.
	cam.near=.035
	root.add_child(cam)
	print("VIEW ",root.size," method=",RenderingServer.get_current_rendering_method()," driver=",RenderingServer.get_current_rendering_driver_name()," tier=",tier," fov=",cam.fov," key=",key.rotation_degrees)
	for name in LOOKS:
		var person=registry.courier("frost",tier) if name=="courier" else registry.citizen(name,tier)
		root.add_child(person)
		var rig=person.find_children("*","Skeleton3D",true,false)[0]
		for i in (2 if "--preview" in args else 4):
			var a: float = POV[i] if i<3 else .34
			var target := Vector3(0,1.627,-.03) if i<3 else Vector3(0,.91,0.)
			cam.position=target+Vector3(sin(a),.014,-cos(a))*(.885 if i<3 else 4.05)
			cam.look_at(target)
			for tone in TONES:
				if "--preview" in args and tone!=TONES[i]:continue
				key.light_color=Color(tone)
				await process_frame
				await RenderingServer.frame_post_draw
				var image:=root.get_texture().get_image()
				var id:="%s_%s_%s" % [name,i,tone]
				if image==null or image.is_empty() or image.save_png(stage+"/"+id+".png")!=OK:
					quit(3)
					return
				var patch:=image.get_region(Rect2i(image.get_size()/2-Vector2i(24,24),Vector2i(48,48)))
				patch.resize(1,1,Image.INTERPOLATE_LANCZOS)
				print("MATCH ",id," from=",cam.position," at=",target," bones=",rig.get_bone_count()," center=",patch.get_pixel(0,0)," draws=",root.get_render_info(COUNTERS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," primitives=",root.get_render_info(COUNTERS,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," video_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
				counter+=1
		person.free()
		for f in 2:await process_frame
	print("MATCHED_DONE ",counter)
	quit(0 if counter==(10 if "--preview" in args else 40) else 1)
