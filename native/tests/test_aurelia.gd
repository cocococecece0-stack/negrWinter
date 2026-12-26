extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const Chapter = preload("res://native/aurelia.gd")
const SLOT := "aurelia_qa"
const PATH := "user://worlds/aurelia_qa/morozov_north_004.json"
var demo
var city
var touch
var p

func _initialize():
	call_deferred("_run")

func clear_slot():
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(PATH+suffix)

func enter():
	if is_instance_valid(demo): demo.free()
	demo = Demo.instantiate()
	demo.save_slot = SLOT
	root.add_child(demo)
	city = demo.districts
	p = demo.player
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	if not demo.mission.completed:
		demo.mission._set_stage(3)
		demo.mission._process(.016)
		city.signals = 255
		demo.world.progress["relays"] = 255
		demo.world.save_world()
	demo.transit.toggle()
	demo.transit.choose(8)
	assert(city.aurelia)

func tap(key: String):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 4
		e.position = root.get_visible_rect().size*touch.ACTIONS[key]
		e.pressed = down
		touch.handle_touch(e)

func walk(x: float,z: float):
	var dest := Vector3(x,0,z)+Chapter.HUB
	p.touch_sprint = true
	for i in 1300:
		var v: Vector3 = dest-p.position
		v.y = 0
		if v.length()<.26: break
		var d: Vector3 = p.global_basis.inverse()*v.normalized()
		p.touch_move = Vector2(d.x,d.z)
		await physics_frame
	p.touch_move = Vector2.ZERO
	p.touch_sprint = false
	await physics_frame
	print("Aurelia ",p.position-Chapter.HUB)
	assert(Vector2(p.position.x-dest.x,p.position.z-dest.z).length()<.4)

func _run():
	for choice in ["send","rewind"]:
		clear_slot()
		enter()
		assert(city.chapter.stage==0)
		assert(not p.interact_aimed())
		await walk(-11,26)
		assert(city.chapter.stage==1)
		await walk(0,26)
		await walk(0,-94)
		tap("USE")
		assert(city.chapter.direction==1)
		demo.transit.toggle()
		assert(not demo.transit.opened)
		for tick in 250: await physics_frame
		assert(city.chapter.stage==2 and p.is_on_floor())
		assert(not p.rewind_aimed())
		enter()
		assert(city.chapter.stage==2)
		await walk(0,-103)
		await walk(99,-103)
		assert(p.position.y>48 and p.is_on_floor())
		await walk(100,-100)
		tap("USE" if choice=="send" else "REWIND")
		assert(city.chapter.ending==choice)
		await walk(100,-103)
		await walk(0,-103)
		await walk(0,-94)
		tap("USE")
		for tick in 250: await physics_frame
		assert(p.position.y<2 and p.is_on_floor())
		assert(city.travel(0))
		assert(city.chapter==null and demo.get_node("Snowfall").visible)
		enter()
		assert(city.chapter.stage==3 and city.chapter.ending==choice)
		assert(city.tiles.size()==25)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_size = Vector2i(1559,720)
		for index in [1,2,3,0,4]:
			tap("SKY")
			await process_frame
			await process_frame
			assert(demo.transit.opened)
			assert(root.get_visible_rect().encloses(demo.transit.panel.get_global_rect()))
			var press := InputEventScreenTouch.new()
			press.index = 8
			press.position = demo.transit.local_stops[index].get_global_rect().get_center()
			press.pressed = true
			touch.handle_touch(press)
			assert(not demo.transit.opened)
			if index<4:
				assert(Chapter.zone(p.position-Chapter.HUB)==index)
		assert(city.chapter.night)
		enter()
		assert(city.chapter.night)
		assert(city.travel(0))
		assert(not city.tower_material.get_shader_parameter("after_dark"))
	clear_slot()
	print("PASS: Aurelia street, lift, rooftop checkpoint, both archive choices, descent and return")
	quit(0)
