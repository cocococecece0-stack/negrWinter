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
