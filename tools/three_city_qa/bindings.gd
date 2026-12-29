extends SceneTree
## Exercise live instances. Run against an editor import with mobile & desktop cache.
## Read texture resources only, never the viewport. Each expected channel must
## resolve to the same resource as the canonical path, including software decodes.
const Maps = preload("res://native/morozov_surface_detail.gd")
const Library = preload("res://assets/pbr_library/catalog.gd")
const Night = preload("res://assets/noctis/finish.gd")
const Front = preload("res://native/morozov_facades/front.gd")
const V5 := "res://assets/two_city_v5/"
var checked := {}
var slots := 0

func _initialize():
	call_deferred("_run")

func _slot(mat: ShaderMaterial, key: String, path: String, normal := false, rg := false):
	var expected := Maps.vram_plate(path,normal,rg)
	assert(mat.get_shader_parameter(key)==expected,str(mat.shader.resource_path," ",key," != ",path))
	slots += 1
	if checked.has(path): return
	var config := ConfigFile.new()
	assert(config.load(path+".import")==OK,path)
	assert(config.get_value("params","mipmaps/generate") and expected.get_image().has_mipmaps(),path)
	assert(not config.get_value("params","process/normal_map_invert_y",false),path)
	var formats := []
	for target in ["astc","etc2","bptc","s3tc"]:
		var cached: String = config.get_value("remap","path."+target,"")
		if cached.is_empty(): continue
		assert(FileAccess.file_exists(cached),cached)
		formats.append(target)
	assert("astc" in formats or "etc2" in formats,path)
	assert("bptc" in formats or "s3tc" in formats,path)
	checked[path] = formats

func _geometry(demo):
	var dressing = demo.get_node("StreetDressing")
	for side in [-1,1]:
		for block in 2:
			for variant in 2:
				var key := "Fir_%d_%d_%d_"%[side,block,variant]
				var near = dressing.get_node(key+"near")
				var far = dressing.get_node(key+"far")
				assert(near.custom_aabb.has_volume() and near.custom_aabb==far.custom_aabb)
				assert(near.visibility_range_end==far.visibility_range_begin)
				for batch in [near,far]:
					assert(batch.multimesh.mesh.surface_get_material(1)==dressing.foliage)
	_slot(dressing.foliage,"needles",V5+"fir.png")
	_slot(dressing.foliage,"needle_n",V5+"fir_nor_gl.jpg",true)
	_slot(dressing.foliage,"needle_arm",V5+"fir_arm.jpg")
	for tier in ["mobile","mobile_far","pc"]:
		for name in ["coach","estate"]:
			var mesh: Mesh = load("res://assets/morozov_props/"+tier+"/"+name+".obj")
			var contact := {}
			for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				assert(p.y>=-.005) # PC estate has 4.1 mm tread blocks.
				if p.y<.001: contact[Vector2(signf(p.x),signf(p.z))] = true
			assert(contact.size()==4,tier+" "+name)
	var parts := Front.Parts.new()
	for mobile in [true,false]:
		for enclosed in [true,false]:
			var m := Front.Kit.new()
			Front._balcony(m,parts,mobile,0.,3.15,Color.WHITE,enclosed)
			var cap := AABB(m.vertices[-1],Vector3.ZERO)
			for p in m.vertices.slice(-24): cap = cap.expand(p)
			var parapet := 0.
			for p in parts.arrays("mobile" if mobile else "pc","parapet")[Mesh.ARRAY_VERTEX]:
				if p.z>=cap.position.z: parapet = maxf(parapet,p.y)
			assert(absf(cap.position.y-3.15-parapet)<.01)
			if enclosed: assert(cap.position.z>1.22)

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	_geometry(demo)
	for id in 8:
		assert(city.travel(id))
		demo.player.set_physics_process(false)
		await process_frame
		await process_frame
		var station = city.tiles[city.center].get_node("WaitingRoom/Shelter")
		for i in 3:
			_slot(station.material_override,["cement","cement_normal","cement_arm"][i],Library.path("slab",i),i==1)
		for key in ["winter","winter_surface"]:
			_slot(city.basic,key,V5+key+".png")
		var bank = city.get_node("MorozovSnowBanks")
		for i in 3:
			_slot(bank.material_override,"frozen_"+Library.CHANNELS[i],Library.path("ice",i),i==1,i==2)
	assert(city.travel(9))
	assert(city.basic.get_shader_parameter("winter")==null)
	var view = city.line.view
	for i in 3:
		var suffix: String = ["","_n","_arm"][i]
		_slot(view.paving,"cement"+suffix,"res://assets/pbr_refinement/quay_"+["diff_1k.jpg","nor_gl_1k.jpg","armh.png"][i],i==1)
		_slot(view.trim,"timber"+suffix,Library.path("oak",i),i==1,i==2)
	assert(city.travel(10))
	var night := Night.material()
	for channel in ["diff","arm","nor_gl"]:
		var normal: bool = channel=="nor_gl"
		for key in ["wall","court","paving","trim"]:
			var file: String = {"wall":"castle_wall_slates","court":"cobblestone_floor_07","paving":"monastery_stone_floor","trim":"guild"}[key]
			var source: String = Night.ROOT+file+"_"+channel+(".jpg" if key=="trim" else "_1k.jpg")
			if key=="wall" and channel!="arm":
				source = "res://assets/pbr_refinement/ashlar_"+channel+"_1k.jpg"
			_slot(night,key+"_"+channel,source,normal)
		for family in ["cargo","atelier"]:
			_slot(Night.stock(family),channel,Night.ROOT+family+"_"+channel+".jpg",normal)
	for i in 3:
		_slot(night,"oak_"+Library.CHANNELS[i],Library.path("oak",i),i==1,i==2)
	demo.free()
	print("BINDINGS_PASS slots=",slots," unique imports=",checked.size())
	quit()
