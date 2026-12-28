extends "res://native/tests/test_aurelia.gd"
## Exercise the actual 5x5 streamer over the 5x7 playable grid plus two rings.
const HUB := Vector3(12000,0,0)

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7},true)
	assert(city.travel(9))
	p.set_physics_process(false)
	var blocks = city.canal.roofs.blocks
	var library = city.line.get_node("WorldAssets")
	var stock := {}
	var arcades := 0
	var outlets := 0
	var exhibits := {}
	var before := {}
	var totals := [0,0]
	var plans := {}
	for z in [-3,0,3]:
		for x in [-2,0,2]:
			p.position = HUB+Vector3(100*x,1,100*z)
			city.stream(p.position)
			await process_frame
			await process_frame
			assert(city.tiles.size()==25)
			for key in city.tiles:
				var cell: Vector2i = key-Vector2i(120,0)
				if before.has(cell): continue
				var tile: Node = city.tiles[key]
				if cell==Vector2i.ZERO:
					assert(tile.get_node("QuayService").multimesh.instance_count==3)
				if tile.has_node("Port"):
					var port = tile.get_node("Port")
					assert(port.get_meta("world_assets",false))
					var quantity := 0
					for item in port.get_node("Exhibit").get_children():
						if item is MultiMeshInstance3D and item.material_override==library.finish:
							if item.name.begins_with("MarbleLid") or item.name.begins_with("ExhibitionCase"): continue
							quantity += item.multimesh.instance_count
					exhibits[port.index] = quantity
					assert(quantity==24)
				for front in tile.get_children():
					if front.has_meta("arcade"): arcades += 1
					if not front.has_meta("market_bay"): continue
					outlets += 1
					var plan_id: int = front.get_meta("market_bay")
					if stock.has(plan_id): continue
					var x_bay := (posmod(-plan_id,6)-2.5)*4.3
					for distance: float in [5.,24.]:
						library.market.follow(library,city.line,front.to_global(Vector3(x_bay,1.5,distance)),true)
						var lod := int(distance>20.)
						for k in [0,2]:
							assert(library.market.batches[k+lod].multimesh.visible_instance_count>0)
					stock[plan_id] = true
				var row: PackedFloat32Array = tile.get_meta("distant_towers")
				assert(tile.get_node("CanalTowers").material_override==blocks.palette.walls)
				assert(tile.get_node("CanalStreet").material_override==city.line.view.paving)
				var count := 0
				for i in range(0,row.size(),16):
					if is_equal_approx(row[i],26.) and is_equal_approx(row[i+10],20.):
						var plan: int = blocks.style(cell,count)
						assert(roundi(row[i+15]*8.)==plan+1)
						plans[plan] = plans.get(plan,0)+1
						count += 1
				assert(count==4)
				totals[int(absi(cell.x)>2 or absi(cell.y)>3)] += count
				before[cell] = true
	print("V4_FITTINGS shops ",outlets," arcade ",arcades," galleries ",exhibits)
	assert(outlets==385 and arcades==3)
	assert(stock.size()==6 and exhibits.size()==4 and library.market.batches.size()==6)
	assert(totals==[140,256] and plans.size()==6 and before.size()==99)
	assert(blocks.distance_mat.get_shader_parameter("rooms")==blocks.palette.walls.get_shader_parameter("rooms"))
	assert(city.travel(0))
	await process_frame
	assert(blocks.distance_mat.get_shader_parameter("rooms")==null)
	demo.queue_free()
	await process_frame
	clear_slot()
	print("PASS: Xinhai V4 buildings ",totals," plans ",plans)
	quit()
