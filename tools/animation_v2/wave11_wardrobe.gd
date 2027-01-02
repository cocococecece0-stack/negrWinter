extends SceneTree
## Current imported wardrobe, same cold and tungsten keys at both revisions.
## Readback is intentionally outside the timing fixture. Do not profile it.
const Catalog=preload("res://assets/skins/v4/catalog.tres")
const ROSTER=["courier","north12","gallery","dispatch","archive","bakery","smith"]
var pages:={}
var folder:=""
var capture:=false

func _initialize():
	call_deferred("run")

func textures(material:Material):
	for prop in material.get_property_list():
		if prop.type!=TYPE_OBJECT:continue
		var page=material.get(prop.name)
		if not page is Texture2D or page.resource_path.is_empty() or pages.has(page.resource_path):continue
		var data:Image=page.get_image()
		assert(data and not data.is_empty())
		pages[page.resource_path]=data.get_data_size()
		print("MAP11 ",page.resource_path," size=",data.get_size()," format=",data.get_format()," mips=",data.get_mipmap_count()," bytes=",data.get_data_size())

func audit(person:Node3D,label:String):
	var rigs:=person.find_children("*","Skeleton3D",true,false)
	assert(rigs.size()==1)
	var rig:Skeleton3D=rigs[0]
	var batches:=0
	var tris:=0
	var materials:={}
	for part in rig.find_children("*","MeshInstance3D",true,false):
		assert(part.skin and part.mesh and part.get_node(part.skeleton)==rig)
		for i in part.mesh.get_surface_count():
			batches+=1
			tris+=part.mesh.surface_get_array_index_len(i)/3
			var mat:Material=part.get_active_material(i)
			assert(mat)
			if not materials.has(mat):
				textures(mat)
				materials[mat]=true
	print("SKIN11 ",label," rig=",rig.get_bone_count()," batches=",batches," mats=",materials.size()," tris=",tris)

func run():
	assert(DisplayServer.get_name()!="headless")
	var args:=OS.get_cmdline_user_args()
	folder=OS.get_environment("CAPTURE_DIR")
	capture=args.has("--strip")
	if capture:assert(folder.is_absolute_path() and not folder.begins_with(ProjectSettings.globalize_path("res://")))
	var room:=WorldEnvironment.new()
	room.environment=Environment.new()
	room.environment.background_color=Color("40494e")
	room.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	room.environment.ambient_light_color=Color("e4eaf5")
	room.environment.ambient_light_energy=.58
	root.add_child(room)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-31,148,0)
	key.light_energy=1.6
	root.add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-24,-39,0)
	rim.light_energy=.61
	rim.light_color=Color("bbd8ff")
	root.add_child(rim)
	var camera:=Camera3D.new()
	camera.fov=28.
	camera.near=.035
	root.add_child(camera)
	var target:=Vector3(0,1.627,-.03)
	print("RENDER11 ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_current_rendering_driver_name()," ",RenderingServer.get_video_adapter_name()," size=",root.size)
	for tier in ["mobile","far","pc"]:
		pages.clear()
		for id in ROSTER:
			var person:Node3D=Catalog.courier("frost",tier) if id=="courier" else Catalog.citizen(id,tier)
			root.add_child(person)
			audit(person,tier+"/"+id)
			if tier=="mobile" or args.has("--all-lights"):
				for i in 2:
					var angle:float=[0.,.73][i]
					camera.position=target+Vector3(sin(angle),.014,-cos(angle))*.885
					camera.look_at(target)
					key.light_color=Color(["bad9ff","ffd3ac"][i])
					await process_frame
					await RenderingServer.frame_post_draw
					var image:=root.get_texture().get_image()
					assert(image and not image.is_empty())
					var ref:="%s_%s_%d"%[tier,id,i]
					if capture:assert(image.save_png(folder.path_join(ref+".png"))==OK)
					var skin:=image.get_pixelv(image.get_size()/2)
					assert(skin.v>.025 and skin.v<.995 and skin.r>skin.b)
					print("FACE11 ",ref," rgb=",skin," draws=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," tris=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," tex_live=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
			person.free()
			await process_frame
		assert(not pages.is_empty())
		var total:=0
		for b in pages.values():total+=b
		print("TIER11 ",tier," unique=",pages.size()," bytes=",total)
	print("WARDROBE11_PASS")
	quit()
