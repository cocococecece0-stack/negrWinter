extends SceneTree
## Headless streaming and district coverage. Count each in-bounds plot once.
func _initialize():
	call_deferred("_run")

func _run():
	var counts := {}
	for profile in ["pc","mobile","mobile_far"]:
		var scene = load("res://assets/aurelia_art/roof_"+profile+".glb").instantiate()
		for id in ["Chiller","Cistern"]:
			var part: MeshInstance3D = scene.find_child(id,true,false)
			var aabb := part.get_aabb()
			assert(absf(aabb.position.y)<.023)
			assert(aabb.size.y > (9.7 if id=="Cistern" else 2.25))
			var faces: int = part.mesh.surface_get_array_index_len(0)/3
			assert(faces>0 and faces<counts.get(id,5000))
			counts[id] = faces
			var arrays := part.mesh.surface_get_arrays(0)
			assert(arrays[Mesh.ARRAY_TEX_UV].size()==arrays[Mesh.ARRAY_VERTEX].size())
			print(profile," ",id," tris ",faces," size ",aabb.size)
		scene.free()
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	demo.transit.toggle()
	demo.transit.choose(8)
	if demo.transit.opened or not demo.districts.aurelia:
		push_error("Unreachable Aurelia")
		quit(1)
		return
	demo.player.set_physics_process(false)
	var home: Vector3 = demo.districts.point(8)
	var chapter = demo.districts.chapter
	var layers: TextureLayered = chapter.art.wall.get_shader_parameter("suites")
	assert(layers.get_layers()==16 and layers.has_mipmaps())
	check_materials(chapter,demo.districts.Visual.mobile())
	var tables := 0
	var seen := {}
	var totals := [0,0,0,0]
	var fronts := [0,0,0,0]
	var tiles := [0,0,0,0]
	var plan := preload("res://native/aurelia_art/parcels.gd").survey()
	for x in [-8,-3,2,7,8]:
		for z in [-8,-3,2,7,8]:
			demo.player.position = home+Vector3(100*x,1,100*z)
			demo.districts.stream(demo.player.position)
			for key in demo.districts.tiles:
				if seen.has(key): continue
				seen[key] = true
				var tile = demo.districts.tiles[key]
				var area: int = chapter.zone(tile.position-home)
				tiles[area] += 1
				assert(not tile.has_meta("street_source"))
				var props: Dictionary = tile.get_meta("street_props")
				assert(props.canopy.size()==4)
				for t: Transform3D in props.get("bistro",[]):
					assert(area==1 and is_equal_approx(t.origin.y,.086))
					tables += 1
				var packed := {}
				for part in tile.get_meta("street_sections"):
					var stride := 16 if part.material==chapter.art.wall else 20
					assert(part.packed.size()%stride==0 and part.box.has_volume())
					packed[part.material] = packed.get(part.material,0)+part.packed.size()
				var wall := false
				var street := false
				var skins := 0
				var shops := 0
				for node in tile.get_children():
					if node is MultiMeshInstance3D:
						if packed.has(node.material_override):
							var shell: bool = node.material_override==chapter.art.wall
							assert(packed[node.material_override]==node.multimesh.instance_count*(16 if shell else 20))
							if shell: assert(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
							else: assert(not node.visible)
							packed.erase(node.material_override)
						wall = wall or node.material_override==chapter.art.wall
						street = street or node.material_override==(chapter.art.quay if area%2 else chapter.art.street)
					if not node is MeshInstance3D: continue
					var p: Vector3 = node.global_position-home
					if maxf(absf(p.x),absf(p.z))>=1000.: continue
					if node.has_meta("retail") and node.material_override==chapter.art.lobby: shops+=1
					if node.mesh in chapter.skyline.meshes.values() and absf(node.position.x)==29.: skins+=1
				assert(wall and street and packed.is_empty())
				var lots := 0
				for i in 2:
					for j in 2:
						var at := Vector2i(key.x-80,key.y)*2+Vector2i(i,j)
						if at.x <= -20 or at.x>20 or at.y <= -20 or at.y>20: continue
						if plan.get_pixelv(at+Vector2i(30,30)).b>0.: lots+=1
				assert(skins==lots and shops==lots,"%s lots %s shells %s shops %s"%[key,lots,skins,shops])
				totals[area]+=skins
				fronts[area]+=shops
			await process_frame
	print("Tiles ",tiles," shells ",totals," podiums ",fronts)
	assert(seen.size()==441 and tables>0)
	print("Bistro placements in streamed tiles ",tables)
	var original = chapter.art.previous_sky
	assert(demo.districts.travel(0))
	assert(demo.weather_environment.environment.sky==original)
	assert(demo.districts.travel(8))
	assert(demo.districts.travel(0))
	print("PASS: all streamed tiles, podiums, skyline, weather ownership and round trips")
	quit()

func check_materials(chapter, mobile: bool):
	var art = chapter.art
	for pair in [[art.street,["aggregate","slab","masonry"]],[art.quay,["aggregate","slab","masonry"]],
			[art.wall,["brick","stone"]],[art.lobby,["alloy","stone","oak"]]]:
		for slot in pair[1]:
			for ch in ["diff","nor_gl","arm"]:
				var tex: Texture2D = pair[0].get_shader_parameter(slot+"_"+ch)
				assert(tex and tex.get_width()==1024,slot+"_"+ch)
	assert(art.street.get_shader_parameter("macro_asphalt").get_width()==(1024 if mobile else 2048))
	assert(art.quay.get_shader_parameter("slab_diff")!=art.street.get_shader_parameter("slab_diff"))
	for id in chapter.street.PROPS+["bistro"]:
		var mat: StandardMaterial3D = chapter.street.finishes[id]
		assert(mat.ao_enabled and mat.normal_enabled and mat.ao_texture.get_width()==512)
		assert(mat.ao_texture==mat.roughness_texture and mat.ao_texture==mat.metallic_texture)
		assert(mat.ao_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_RED)
		assert(mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
		assert(mat.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE)
		var compact: bool = id=="bistro" or (mobile and id!="painted_wooden_bench")
		assert(mat.normal_texture.get_width()==(512 if compact else 1024))
		assert(mat.albedo_texture.get_size()==mat.normal_texture.get_size())
		var model: Mesh = art.streets.groups[id].mesh
		var data := model.surface_get_arrays(0)
		assert(data[Mesh.ARRAY_TEX_UV] and data[Mesh.ARRAY_NORMAL] and data[Mesh.ARRAY_TANGENT])
		if id=="bistro":
			assert(model.get_aabb().size.z<=2.8 and model.get_aabb().size.x<=.8)
			continue
		var caster: Mesh = art.streets.groups[id+"_depth"].mesh
		assert(caster.surface_get_array_index_len(0)<model.surface_get_array_index_len(0))
		assert(caster.get_aabb().size.distance_to(model.get_aabb().size)<.01)
		assert(absf(caster.get_aabb().position.y)<.002)
	print("PASS: actual shader bindings, geometry, prop channels and shadow bounds, mobile=",mobile)
