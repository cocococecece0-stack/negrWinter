extends SceneTree
## Validate actual imported assets, shared finishes and game bindings.
## Run after --editor --import, once with -- --touch and once without it.
const Catalog = preload("res://assets/pbr_library/catalog.gd")
const Profile = preload("res://native/morozov_visual_profile.gd")
const Demo = preload("res://native/morozov_destructible_demo.tscn")
var seen := {}
var bytes := {"mobile":0,"pc":0}
var formats := {}

func _initialize():
	call_deferred("_run")

func _texture(path: String, side: int, normal := false):
	if seen.has(path): return
	seen[path] = true
	var config := ConfigFile.new()
	assert(config.load(path+".import")==OK,path)
	assert(config.get_value("params","compress/mode")==2,path)
	assert(config.get_value("params","mipmaps/generate"),path)
	assert(config.get_value("params","compress/normal_map")== (1 if normal else 2),path)
	assert(not config.get_value("params","process/normal_map_invert_y"),path)
	var desktop := config.has_section_key("remap","path.bptc")
	for suffix in (["astc","bptc"] if desktop else ["etc2","s3tc"]):
		var file := FileAccess.open(config.get_value("remap","path."+suffix),FileAccess.READ)
		assert(file,path+" "+suffix)
		assert(file.get_buffer(4).get_string_from_ascii()=="GST2")
		assert(file.get_32()==1 and file.get_32()==side and file.get_32()==side,path)
		file.seek(36)
		assert(file.get_32()==0 and file.get_16()==side and file.get_16()==side,path)
		var levels := file.get_32()
		assert(1<<levels==side,path)
		var fmt := file.get_32()
		var expected := {"astc":Image.FORMAT_ASTC_4x4, "bptc":Image.FORMAT_BPTC_RGBA,
			"etc2":Image.FORMAT_ETC2_RG11 if normal else Image.FORMAT_ETC2_RGB8,
			"s3tc":Image.FORMAT_RGTC_RG if normal else Image.FORMAT_DXT1}
		assert(fmt==expected[suffix],path+" "+str(fmt))
		var size := 0
		for level in levels+1:
			var blocks := maxi(1,(side>>level)>>2)
			size += blocks*blocks*(16 if desktop or normal else 8)
		assert(file.get_length()==file.get_position()+size,path)
		bytes["mobile" if suffix in ["astc","etc2"] else "pc"] += size
		formats[suffix] = formats.get(suffix,0)+1

func _portal(node: MeshInstance3D, tier: String):
	var mesh := node.mesh
	assert(mesh.get_surface_count()==1)
	var a := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	assert(uv.size()==uv2.size() and uv.size()==a[Mesh.ARRAY_VERTEX].size())
	var tags := {}
	for i in uv.size():
		assert(uv2[i].is_finite() and uv[i].is_finite())
		assert(uv2[i].x>=-.001 and uv2[i].x<=1.001 and uv2[i].y>=-.001 and uv2[i].y<=1.001)
		tags[roundi(uv[i].x/64.)] = true
	for key in 8: assert(tags.has(key))
	var tris: int = mesh.surface_get_array_index_len(0)/3
	assert(tris<{"pc":20000,"mobile":11500,"mobile_far":2500}[tier])
	var mat := node.material_override as ShaderMaterial
	assert(mat.get_shader_parameter("contact").get_width()==512)
	for pack in ["cladding","joinery","masonry","snow"]:
		for channel in Catalog.CHANNELS:
			assert(mat.get_shader_parameter(pack+"_"+channel) is Texture2D)
	print("PORTAL ",tier," tris=",tris," uv2=",uv2.size()," tags=",tags.size())

func _run():
	for id in Catalog.SETS:
		var entry: Array = Catalog.SETS[id]
		assert(entry[1]>0.)
		for i in 3:
			_texture(Catalog.path(id,i),2048 if entry[3]>=0 and i<2 else 1024,i==1)
		if entry[3]<0:
			var mat := Catalog.finish(id)
			assert(mat.orm_texture and mat.normal_enabled and mat.ao_enabled and mat.albedo_texture)
			assert(is_equal_approx(mat.uv1_scale.x*entry[1],1.))
	for name in ["bark_arm","basket_arm","fir_arm","fir_nor_gl"]:
		_texture("res://assets/pbr_library/"+name+"_1k.jpg",1024,"nor_gl" in name)
	for tier in ["mobile","pc","mobile_far"]:
		_texture("res://assets/severnaya/"+tier+"_ao.png",512)
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	var stair = demo.get_node("Stairwell")
	var near = stair.get_node("Portal")
	var far = stair.get_node("PortalFar")
	_portal(near,"mobile" if Profile.mobile() else "pc")
	_portal(far,"mobile_far")
	assert(near.custom_aabb==far.custom_aabb)
	assert(near.visibility_range_end==far.visibility_range_begin)
	var street = demo.get_node("WinterStreet")
	var weather = demo.get_node("Weather")
	var env: Environment = weather.environment
	for mode in [0,1,2,0]:
		weather.set_weather(mode)
		assert(env.tonemap_mode==Environment.TONE_MAPPER_AGX)
		assert(env.fog_mode==Environment.FOG_MODE_DEPTH)
		assert(env.fog_depth_begin>=23. or mode==2)
		assert(near.material_override.get_shader_parameter("night")==float(mode==1))
		assert(demo.districts.basic.get_shader_parameter("yard_orm") is Texture2D)
		assert(demo.districts.get_node("MorozovSnowBanks").material_override.get_shader_parameter("frozen_arm") is Texture2D)
		for finish in street.get_node("ParkedCars").finishes:
			assert(finish.get_shader_parameter("snow_arm") is Texture2D)
			var slot: int = finish.get_shader_parameter("panel")
			var param: String = ["metal_arm","pane_arm","pressure_atlas"][slot]
			assert(finish.get_shader_parameter(param) is Texture2D)
		if Profile.mobile(): assert(not (env.ssr_enabled or env.ssao_enabled or env.volumetric_fog_enabled))
	for room in ["Flat_01","Flat_02","Shop","Workshop"]:
		var shell = demo.interiors.get_node(room+"/RoomShell")
		var key: String = room.to_lower().replace("_","")
		demo.interiors._floor_resident(key,true)
		assert(shell.material_override.get_shader_parameter("floor_arm") is Texture2D)
		demo.interiors._floor_resident(key,false)
		assert(shell.material_override.get_shader_parameter("floor_arm")==null)
	assert(demo.districts.travel(0))
	await process_frame
	await process_frame
	var stop = demo.districts.tiles[Vector2i.ZERO].get_node("WaitingRoom/Shelter")
	assert(stop.material_override.get_shader_parameter("m10"))
	assert(stop.material_override.get_shader_parameter("timber_arm") is Texture2D)
	var kerb = demo.get_node("StreetDressing/Kerbstones")
	assert(kerb.multimesh.instance_count==40)
	assert(kerb.material_override.get_shader_parameter("slab_arm") is Texture2D)
	demo.districts.signals = 255
	assert(demo.districts.travel(8))
	assert(env.tonemap_mode==Environment.TONE_MAPPER_FILMIC and env.fog_mode==Environment.FOG_MODE_EXPONENTIAL)
	assert(demo.districts.basic.get_shader_parameter("yard_orm")==null)
	assert(demo.districts.travel(0))
	assert(env.tonemap_mode==Environment.TONE_MAPPER_AGX)
	print("SEVERNAYA_PASS sets=",Catalog.SETS.size()," paths=",seen.size()," formats=",formats," bytes=",bytes)
	quit()
