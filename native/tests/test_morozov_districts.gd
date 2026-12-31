extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const PATH := "user://worlds/district_test/morozov_north_004.json"
var demo

func _initialize():
	call_deferred("_run")

func clean():
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(PATH+suffix)

func tap(p: Vector2):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 2
		e.position = p
		e.pressed = down
		demo.get_node("TouchControls").handle_touch(e)

func _run():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1559,720)
	clean()
	demo = Demo.instantiate()
	demo.save_slot = "district_test"
	root.add_child(demo)
	var city = demo.districts
	var map = demo.transit
	for param in ["asphalt","asphalt_n","asphalt_r","metal","metal_n","metal_arm","cement","cement_n","cement_arm","snow","snow_n"]:
		var texture = city.basic.get_shader_parameter(param)
		assert(texture is Texture2D)
		assert(texture.get_width() >= 1024)
	for mat in [city.masonry,city.tower_material]:
		assert(mat.get_shader_parameter("wall") is Texture2D)
		assert(mat.get_shader_parameter("wall_n") is Texture2D)
		assert(mat.get_shader_parameter("wall_arm") is Texture2D)
	assert(city.basic.get_shader_parameter("cement_arm")==city.tower_material.get_shader_parameter("wall_arm"))
	assert(is_equal_approx(city.tower_material.get_shader_parameter("plate_m"),2.1023))
	var photos = preload("res://native/morozov_surface_detail.gd")
	for slot in ["snow","ruts"]:
		for suffix in ["","_n","_arm"]:
			var scan: Texture2D = city.basic.get_shader_parameter(slot+suffix)
			assert(scan.get_width()==1024 and scan.get_height()==1024)
			var file := "snow_01" if slot=="snow" else "snow_05"
			var channel: String = {"":"diff", "_n":"nor_gl", "_arm":"arm"}[suffix]
			assert(scan==photos.vram_plate("res://assets/streets/%s_%s_1k.jpg" % [file,channel],suffix=="_n",suffix=="_arm"))
	assert(city.masonry.get_shader_parameter("wall") != city.tower_material.get_shader_parameter("wall"))
	var touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	assert(not city.travel(8))
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	await process_frame
	await process_frame
	tap(demo.get_node("MissionHUD").explore_label.get_global_rect().get_center())
	for i in 9:
		await process_frame
		await process_frame
		assert(map.opened and root.get_visible_rect().encloses(map.panel.get_global_rect()))
		if i == 0:
			tap(map.entries[8].get_global_rect().get_center())
			assert(map.opened and not city.aurelia)
		tap(map.entries[i].get_global_rect().get_center())
		assert(not map.opened and city.active)
		assert(city.region(demo.player.position) == i)
		assert(city.tiles.size() == 25)
		assert(not city.bus.waiting and not city.bus.riding)
		for x in range(-2,3):
			for z in range(-2,3):
				var key:Vector2i=city.center+Vector2i(x,z)
				assert(city.tiles.has(key) and city.tiles[key].is_inside_tree())
		var batches := 0
		var furniture := 0
		var corners := 0
		var gables := 0
		var service := 0
		var tile: Node3D = city.tiles[city.center]
		if i==5:
			var kit = city.fronts.winter
			assert(kit.court_hidden(Vector3(22,11,18),31.5))
			assert(not kit.court_hidden(Vector3(-18,3,-11),31.5))
			assert(not kit.court_hidden(Vector3(38,2,-6),31.5))
			assert(not kit.court_hidden(Vector3(22,33,18),31.5))
			assert(kit.courtyards.size()<=8 and not kit.courtyards.is_empty())
		if i<8:
			var names := ["NorthMarket","StationArcade","FoundryStacks","PortHoists","WinterGarden","TransmissionSpire","HeatPlant","ControlTower"]
			var feature := tile.get_node(names[i]) as MeshInstance3D
			assert(feature.mesh.get_surface_count()==1 and feature.mesh.surface_get_array_index_len(0)<12000)
			assert(feature.get_node("Silhouette").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			assert(feature.get_node("Silhouette").mesh.surface_get_array_index_len(0)<=144)
			assert(tile.has_node("PedestrianCrossing"))
			assert(tile.get_node("PedestrianCrossing").mesh.surface_get_array_index_len(0)<3000)
			assert(tile.has_node("WaitingRoom"))
			assert(tile.has_node("StationStreetScan"))
			assert(tile.get_node("StationStreetScan").material_override.normal_enabled)
			assert(tile.get_node("WaitingRoom").mesh.get_surface_count()==1)
			assert(tile.has_node("Rooflines")==(i!=1))
			if i!=1:
				var crowns: MultiMesh = tile.get_node("Rooflines").get_child(0).multimesh
				assert(crowns.instance_count==(2 if i in [3,7] else 4))
				assert(crowns.mesh==city.fronts.winter.models[i])
				if city.fronts.winter.mobile:
					var proxy: MultiMesh = tile.get_node("Rooflines/RoofShadow").multimesh
					assert(proxy.instance_count==crowns.instance_count)
					assert(proxy.mesh.surface_get_array_index_len(0)<=108)
				assert(crowns.mesh.surface_get_array_index_len(0)<4300)
				assert(crowns.mesh.get_aabb().size.y>2.)
		else:
			assert(city.fronts.winter.models.is_empty())
			assert(city.fronts.winter.returns.is_empty())
			assert(city.fronts.winter.courtyards.is_empty())
		for batch in city.tiles[city.center].get_children():
			if batch is MeshInstance3D and batch.mesh in city.fronts.winter.returns.values():
				service += 1
				assert(batch.mesh.get_surface_count()==1)
				assert(batch.mesh.surface_get_array_index_len(0)<17500)
				assert(batch.mesh.get_aabb().size.y>6.)
				assert(batch.visibility_range_end<=115.)
			if batch is MeshInstance3D and batch.mesh in city.fronts.roofs.values():
				gables += 1
				assert(batch.mesh.get_surface_count()==1)
				assert(batch.mesh.surface_get_array_index_len(0)<1000)
				assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var retail: bool = i==8 and batch is MeshInstance3D and batch.has_meta("retail")
			if retail:
				assert(batch.mesh in city.chapter.art.podium.stock.values())
				assert(_source(batch)==city.chapter.art.lobby)
			if retail or (i!=8 and batch is MeshInstance3D and batch.mesh in city.fronts.cache.values()):
				corners += 1
				assert(batch.mesh.get_surface_count()==1)
				assert(batch.mesh.surface_get_array_index_len(0)<16000)
				assert(batch.visibility_range_end>0. and batch.visibility_range_end<90.)
				assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			if not batch is MultiMeshInstance3D: continue
			if i==8 and batch.name=="PlaneTrees":
				assert(batch.multimesh==city.chapter.street.branches)
				assert(batch.multimesh.instance_count==4)
				assert(batch.visibility_range_end==tile.get_node("PlanterTrees").visibility_range_begin)
				continue
			if i==8 and batch.name=="PlanterTrees":
				assert(batch.multimesh==city.chapter.street.trees)
				assert(batch.multimesh.instance_count==4)
				assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				continue
			if i == 8 and str(batch.name) in city.chapter.street.PROPS:
				assert(batch.multimesh.mesh == city.chapter.street.meshes[str(batch.name)])
				assert(_source(batch) == city.chapter.street.finishes[str(batch.name)])
				furniture += 1
				continue
			batches += 1
			if i==8:
				# PR71 draws the combined stream once. Only shell shadows stay on tiles.
				var art = city.chapter.art
				var mat: Material = _source(batch)
				assert(mat==art.street or mat==art.wall)
				var shell: bool = mat==art.wall
				var stream: MultiMesh = art.streets.groups[mat]
				assert(stream.mesh==batch.multimesh.mesh and stream.use_custom_data!=shell)
				assert(batch.visible==shell)
				assert(batch.cast_shadow==(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shell else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
				var packed := 0
				for section in tile.get_meta("street_sections"):
					if section.material==mat: packed += section.packed.size()
				assert(packed==batch.multimesh.instance_count*(16 if shell else 20))
			elif _source(batch) == city.basic:
				assert(batch.multimesh.use_custom_data)
				assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			else:
				assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
				assert(_source(batch) == (city.masonry if i in [1,2,3,6] else city.tower_material))
		assert(batches == 2)
		assert(service==(corners if i<8 else 0))
		assert(corners==(2 if i in [3,7] else 4))
		if i==1: assert(gables==3)
		if i not in [1,2,3,6]: assert(gables==0)
		assert(furniture == (3 if i == 8 else 0))
		assert(demo.player.is_physics_processing())
		demo.player.touch_move = Vector2(0,-1)
		for tick in 330:
			await physics_frame
			if city.seconds > 0: break
		demo.player.touch_move = Vector2.ZERO
		assert(demo.player.is_on_floor())
		assert(city.seconds > 0)
		if i < 8:
			assert(city.signals == (1<<(i+1))-1)
			tap(root.get_visible_rect().size * touch.ACTIONS["SKY"])
		else:
			assert(city.aurelia and city.found_aurelia)
			assert(city.basic.get_shader_parameter("ruts")==null)
			assert(city.basic.get_shader_parameter("snow_arm")==null)
			assert(city.tower_material.get_shader_parameter("plate_m")==1.)
			assert(not demo.get_node("Snowfall").visible)
	# Select the current city again. Existing cells must still follow this
	# visit's weather and tree LOD and release their resources on departure.
	assert(city.travel(8))
	assert(demo.player.velocity.is_zero_approx())
	await process_frame
	await process_frame
	assert(city.tiles.size()==25)
	assert(city.tiles[city.center].get_node("StreetCorner").material_override==city.chapter.art.lobby)
	assert(city.tiles[city.center].get_node("PlanterTrees").multimesh==city.chapter.street.trees)
	# Only weak references may survive tile eviction. Re-enter the same
	# chapter before exercising the original streamed seam below.
	for visit in 2:
		var old_floor := weakref(city.chapter.floors[0]) as WeakRef
		var old_leaves := weakref(city.chapter.street.trees.mesh.surface_get_material(1)) as WeakRef
		assert(old_leaves.get_ref().get_shader_parameter("foliage") is Texture2D)
		assert(city.chapter.floors[0].get_shader_parameter("stone").get_width()==1024)
		assert(city.travel(0))
		await process_frame
		await process_frame
		assert(old_floor.get_ref()==null and old_leaves.get_ref()==null)
		for mat in [demo.facades.concrete,demo.structure.base_material,demo.get_node("WinterStreet").materials.concrete]:
			assert(mat.albedo_texture==city.tower_material.get_shader_parameter("wall"))
			assert(mat.normal_texture==city.tower_material.get_shader_parameter("wall_n"))
			assert(mat.ao_texture==mat.roughness_texture and mat.ao_texture!=null)
		if visit==0:
			assert(city.travel(8))
			assert(demo.facades.concrete.albedo_texture==null)
			await process_frame
	assert(city.travel(1))
	assert(demo.get_node("Snowfall").visible)
	assert(city.basic.get_shader_parameter("snow").get_width()==1024)
	assert(city.basic.get_shader_parameter("ruts_arm")==photos.vram_plate("res://assets/streets/snow_05_arm_1k.jpg",false,true))
	assert(city.tower_material.get_shader_parameter("wall")==photos.vram_plate("res://assets/streets/concrete_slab_wall_02_diff_1k.jpg"))
	demo.player.rotation = Vector3.ZERO
	demo.player.touch_move = Vector2(0,1)
	for tick in 152:
		await physics_frame
	assert(city.center == Vector2i(-20,1))
	assert(city.tiles.size() == 25 and demo.player.is_on_floor())
	demo.free()
	demo = Demo.instantiate()
	demo.save_slot = "district_test"
	root.add_child(demo)
	assert(demo.districts.signals == 255)
	assert(demo.districts.travel(8))
	clean()
	print("PASS: district texture bindings, two base batches and three Aurelia prop batches, eight districts, touch map, streaming seam, relays, saved unlock and Aurelia return")
	quit(0)

# RenderV4 keeps the authored surface and installs one climate variant.
# Verify both ends of its actual binding rather than guessing by shader name.
func _source(node:GeometryInstance3D)->Material:
	var library=demo.get_node("RenderV4").library
	var id:=node.get_instance_id()
	for link in library.links.get(id,[]):
		if link[1]!=-1: continue
		var entry:Dictionary=library.entries[link[0]]
		assert(entry.refs>0 and entry.mat==node.material_override)
		assert(link[0]==entry.src.get_instance_id() and entry.src==link[2])
		assert(entry.src!=entry.mat and not entry.domain.is_empty())
		return entry.src
	return node.material_override
