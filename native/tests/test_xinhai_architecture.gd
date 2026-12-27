extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")
const X := Canal.HUB.x-Chapter.HUB.x

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send"},true)
	assert(city.travel(9))
	var roofs = city.canal.roofs
	var rises: PackedVector4Array = city.canal.water.get_shader_parameter("rises")
	var seen := {}
	for dx in range(-2,3):
		var tile = city.tiles[Vector2i(120+dx,0)]
		assert(tile.get_node("TeaBenches").multimesh.instance_count==4)
		assert(tile.get_node("TiedArch").mesh.get_surface_count()==1)
		var count := 0
		for child in tile.get_children():
			if not child.has_meta("plan"): continue
			var plan: int = child.get_meta("plan")
			assert(is_equal_approx(roofs.blocks.rise(plan),rises[dx+4][count]))
			seen[plan] = true
			count += 1
		assert(count==4)
	assert(seen.size()==6)
	p.position = Canal.HUB+Vector3(-45,1,20)
	await walk(X-29,20)
	assert(p.position.y>4.2 and p.is_on_floor())
	await walk(X-44,20)
	assert(p.position.y<1.1 and p.is_on_floor())
	assert(city.travel(0))
	assert(roofs.blocks.modules.is_empty() and not roofs.quay.bench)
	clear_slot()
	print("PASS: Xinhai roof plans, reflected profiles, tea promenade climb and cache teardown")
	quit()
