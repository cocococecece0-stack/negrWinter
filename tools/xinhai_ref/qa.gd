extends "res://tools/life/expedition.gd"
## Actual title -> Morozov -> Xinhai travel. Fixed 52° eye at 1.50 m.
## --reference-before expects no new decoration; --reference-after checks it.
## A renderer is optional for geometry/ownership; images only come from GPU.
const HUB:=Vector3(12000,0,0)
const VIEWS:=[
	["lane_rain",Vector3(-43.,1.50,-13.7),Vector3(-5.,2.25,-7.8),3],
	["cafe_rain",Vector3(-36.8,1.50,-15.4),Vector3(-28.8,1.76,-22.65),3],
	["boats_night",Vector3(-39.,1.50,-11.5),Vector3(-24.,1.1,5.5),1]
]
var capture_dir:=OS.get_environment("XH_REF_OUT")
var after:=false

func check_details()->Dictionary:
	var body:StaticBody3D=city.tiles.get(Vector2i(120,0))
	assert(is_instance_valid(body))
	var report:={}
	var expected:=[["NoodleTerrace","MeshInstance3D"],["MooredSampans","MeshInstance3D"],["NoodleSteam","GPUParticles3D"]]
	for item in expected:
		var node=body.get_node_or_null(item[0])
		if after:
			assert(is_instance_valid(node) and node.get_class()==item[1],item[0]+" missing")
			assert(node.get_parent()==body)
			if node is MeshInstance3D:
				var bounds:AABB=node.mesh.get_aabb()
				var triangles:=PackedInt32Array(node.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]).size()/3
				assert(bounds.size.length()>1. and triangles>=100)
				report[item[0]]={"triangles":triangles,"bounds":str(bounds)}
			else:
				assert(node.amount==8 and node.visibility_range_end==20.)
				report[item[0]]={"particles":node.amount}
		else: assert(not node)
	# No new physics body, shape, NPC, action, item or route.
	if after:
		for node_name in ["NoodleTerrace","MooredSampans","NoodleSteam"]:
			var node=body.get_node(node_name)
			assert(node.find_children("*","CollisionObject3D",true,false).is_empty())
		var hull:AABB=body.get_node("MooredSampans").mesh.get_aabb()
		assert(hull.end.x < -10. and hull.position.z > -10. and hull.end.z < 10.)
		# Water-side decoration stays inside the fenced corridor; never
		# intersects the ferry berth on x=26 or existing bridge on x=0.
	report["shape_owners"]=body.get_shape_owners().size()
	var shapes:=0
	var layout:=PackedStringArray()
	for id in body.get_shape_owners():
		var at:=body.shape_owner_get_transform(id)
		for n in body.shape_owner_get_shape_count(id):
			shapes+=1
			var shape:=body.shape_owner_get_shape(id,n) as BoxShape3D
			assert(shape)
			layout.append(str(at,shape.size,body.is_shape_owner_disabled(id)))
	layout.sort()
	report["shape_digest"]="\n".join(layout).sha256_text()
	report["shapes"]=shapes
	report["ferry"]=body.has_node("Port")
	report["territory"]="XINHAI"
	return report

func capture(view:Array):
	var camera:Camera3D=p.camera
	root.disable_3d=true
	p.position=HUB+view[1]-Vector3.UP*camera.position.y
	p.velocity=Vector3.ZERO
	city.stream(p.position)
	camera.look_at(HUB+view[2])
	camera.fov=52.
	city.line.set_sky(view[3])
	var sky=city.line.sky
	if view[3]==3:
		sky.rain.use_fixed_seed=true
		sky.rain.seed=93415
		sky.rain.preprocess=sky.rain.lifetime
		sky.rain.restart(true)
	await ticks(4)
	root.disable_3d=false
	for i in 5: await RenderingServer.frame_post_draw
	var visible:=Viewport.RENDER_INFO_TYPE_VISIBLE
	var result:={"name":view[0],"actual_eye":str(camera.global_position-HUB),"fov":camera.fov,
		"mode":view[3],"logical_viewport":str(root.get_visible_rect().size),"window":str(root.size),
		"draw_calls":root.get_render_info(visible,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives":root.get_render_info(visible,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"static_bytes":OS.get_static_memory_usage()}
	var image:=root.get_texture().get_image()
	assert(image and not image.is_empty() and image.save_jpg(capture_dir.path_join(view[0]+".jpg"),.94)==OK)
	var mean:=0.
	image.resize(32,18,Image.INTERPOLATE_LANCZOS)
	for y in 18:
		for x in 32: mean+=image.get_pixel(x,y).get_luminance()/576.
	assert(mean>.005 and mean<.995)
	result.luma=mean
	print("XH_REF_FRAME ",JSON.stringify(result))
	root.disable_3d=true

func _run():
	assert(OS.get_cmdline_user_args().has("--disposable") and not OS.get_environment("XDG_DATA_HOME").is_empty())
	after=OS.get_cmdline_user_args().has("--reference-after")
	seed(93415)
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(9)
	await ticks(8)
	assert(city.xinhai and not demo.transit.opened)
	# Preserve real ferry/market routes and all shape owners. The test
	# uses the ordinary travelling owner; only camera poses are scripted.
	p.position=HUB+Vector3(-22.,.81,-15.)
	city.stream(p.position)
	await ticks(8)
	print("XH_REF_TOPOLOGY ",JSON.stringify(check_details()))
	if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
		p.set_physics_process(false)
		p.viewmodel.hide()
		demo.get_node("MissionHUD").hide()
		demo.get_node("TouchControls").hide()
		for view in VIEWS: await capture(view)
	print("XH_REF_PASS after=",after," renderer=",RenderingServer.get_current_rendering_method()," adapter=",RenderingServer.get_video_adapter_name())
	quit()
