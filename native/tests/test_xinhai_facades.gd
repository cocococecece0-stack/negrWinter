extends SceneTree
## Architecture is visited in game order, including a local transfer and exit.
## Dummy rendering cannot supply MultiMesh GPU readback. Check its HLOD source.
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const Tier = preload("res://native/morozov_visual_profile.gd")
const ART := "res://assets/xinhai_facades/"

func _initialize():
	call_deferred("_run")

func check_joinery(palette):
	var near_count := 0
	var far_count := 0
	assert(palette.close.size()==6 and palette.far.size()==6)
	for id in ["Pier","Lattice","Fanlight","Door","Eave","Balustrade"]:
		for source in [palette.close,palette.far]:
			var data: Array = source[id]
			var size: int = data[Mesh.ARRAY_VERTEX].size()
			for key in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
				assert(data[key].size()==size)
			assert(data[Mesh.ARRAY_TANGENT].size()==size*4)
			for uv in data[Mesh.ARRAY_TEX_UV]: assert(uv.is_finite())
			for tag in data[Mesh.ARRAY_TEX_UV2]: assert(tag.y>=8. and tag.x<=31.)
		near_count += palette.close[id][Mesh.ARRAY_INDEX].size()/3
		far_count += palette.far[id][Mesh.ARRAY_INDEX].size()/3
	assert(near_count>far_count and far_count<200)
	assert(near_count<(2400 if Tier.mobile() else 6000))
	assert(near_count>(1000 if Tier.mobile() else 3000))
	for key in ["plate","finish_map","rooms"]:
		assert(palette.joinery.get_shader_parameter(key)==palette.walls.get_shader_parameter(key))
	assert(palette.joinery.get_shader_parameter("relief").get_width()==1024)
	var panes := palette.joinery.get_shader_parameter("rooms") as CompressedTexture2DArray
	assert(panes.get_layers()==16 and panes.get_width()==512 and panes.has_mipmaps())
	print("Exterior kit triangles ",near_count," / ",far_count)

func _run():
	var demo = Demo.instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	var other: Shader = city.tower_material.shader
	assert(city.travel(9))
	var blocks = city.canal.roofs.blocks
	var walls: ShaderMaterial = blocks.palette.walls
	check_joinery(blocks.palette)
	var tier := "mobile" if Tier.mobile() else "pc"
	for key in ["plate","finish_map"]:
		var array := walls.get_shader_parameter(key) as CompressedTexture2DArray
		assert(array and array.resource_path.begins_with(ART) and tier in array.resource_path)
		assert(array.get_layers()==8 and array.has_mipmaps())
		assert(array.get_width()==(1024 if Tier.mobile() else 2048))
		assert(array.get_height()==array.get_width())
	assert(city.line.view.skyline.material_override==blocks.distance_mat)
	var plans := {}
	for tile in city.tiles.values():
		var batch := tile.get_node("CanalTowers") as MultiMeshInstance3D
		assert(batch.material_override==walls and walls!=city.tower_material)
		assert(batch.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var data: PackedFloat32Array = tile.get_meta("distant_towers")
		var lot := 0
		var plan := -1
		for i in range(0,data.size(),16):
			if is_equal_approx(data[i],26.) and is_equal_approx(data[i+10],20.):
				var cell := Vector2i(roundi(tile.position.x/100.)-120,roundi(tile.position.z/100.))
				plan = blocks.style(cell,lot)
				plans[plan] = true
				lot += 1
			assert(roundi(data[i+15]*8.)==plan+1)
		assert(lot==4)
	assert(plans.size()==6)
	for mode in [1,2,3,0]:
		city.line.sky.select(mode)
		await process_frame
		await process_frame
		for key in ["night","rain","horizon","zenith"]:
			assert(walls.get_shader_parameter(key)==city.line.view.trim.get_shader_parameter(key))
	assert(city.travel(9))
	city.line.sky.select(3)
	await process_frame
	await process_frame
	assert(walls.get_shader_parameter("rain")==1.)
	assert(city.travel(0))
	assert(blocks.palette==null and blocks.modules.is_empty())
	assert(city.tower_material.shader==other)
	print("PASS: Xinhai facade arrays, six plans, HLOD, weather and teardown ",tier)
	quit()
