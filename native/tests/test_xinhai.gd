extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")

func _run():
	clear_slot()
	enter()
	assert(not city.travel(9))
	for ending in ["send","rewind"]:
		demo.world.progress["aurelia_stage"] = 3
		demo.world.progress["aurelia_ending"] = ending
		assert(demo.world.save_world())
		demo.transit.toggle()
		await process_frame
		await process_frame
		var button = demo.transit.entries[9]
		assert(button.is_visible_in_tree())
		demo.transit.handle(button.get_global_rect().get_center())
		assert(city.xinhai and not city.aurelia and city.chapter==null)
		assert(not demo.get_node("Snowfall").visible)
		if ending=="send":
			var x := Canal.HUB.x-Chapter.HUB.x
			await walk(x,18)
			assert(city.canal.step==1)
			await walk(x,-14)
			await walk(x+100,-14)
			await walk(x+100,-18)
			assert(city.canal.step==2)
			enter()
			assert(city.travel(9) and city.canal.step==2)
			await walk(x,14)
			await walk(x+100,14)
			await walk(x+200,14)
			await walk(x+200,18)
			assert(p.is_on_floor() and city.tiles.size()==25)
		assert(city.canal.step==3 and not city.pin.visible)
		assert(city.travel(0) and demo.get_node("Snowfall").visible)
		assert(city.travel(8) and city.chapter.ending==ending)
	clear_slot()
	print("PASS: Xinhai bridges, travel, both archive outcomes, resume and return")
	quit()
