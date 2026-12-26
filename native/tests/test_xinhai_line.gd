extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")
const X := Canal.HUB.x-Chapter.HUB.x

func open_city():
	enter()
	demo.world.progress["aurelia_stage"] = 3
	demo.world.progress["aurelia_ending"] = "send"
	assert(city.travel(9))
	demo.transit.toggle()
	await process_frame
	await process_frame
	var express = demo.transit.local_stops[5]
	assert(express.visible)
	demo.transit.handle(express.get_global_rect().get_center())
	await physics_frame
	assert(not demo.transit.opened and absf(p.position.z-35.)<.1)

func ride(id: int):
	var line = city.line
	var start: float = p.position.z
	tap("USE")
	assert(city.canal.riding and line.aboard and line.destination==id)
	demo.transit.toggle()
	assert(not demo.transit.opened and not city.travel(0))
	for tick in 300: await physics_frame
	assert(line.passenger.position.x<0.)
	assert(p.position.y>8. and absf(p.position.z-start)>100.)
	assert(city.tiles.size()==25)
	for tick in 325: await physics_frame
	assert(not line.moving() and not city.canal.riding and line.station==id)
	assert(p.is_on_floor() and p.is_physics_processing())
	assert(absf(p.position.z-line.STOPS[id])<.15)
	assert(line.passenger.position.x>3.)

func yard_visit(index: int, z: float):
	var yard = city.line.yards[index]
	await walk(X+24,z)
	assert(city.status().contains(yard.title))
	tap("USE")
	assert(yard.running)
	var start: float = yard.machine.position.x
	for tick in 30: await physics_frame
	assert(absf(yard.machine.position.x-start)>.2)
	assert(p.interact_aimed() and not yard.running)
	tap("USE")
	assert(yard.running)
	await walk(X+4.6,z)

func _run():
	clear_slot()
	await open_city()
	await walk(X+8,32)
	assert(p.interact_aimed() and city.line.grid==0)
	# Play the canal instead of seeding a completed save. Cross the first
	# reach by ferry and return via the north pier bridge.
	await walk(X,32)
	await walk(X,18)
	assert(city.canal.step==1)
	await walk(X,14)
	await walk(X+26,14)
	await walk(X+26,32.6)
	tap("USE")
	assert(city.canal.enabled(1))
	await walk(X+26,12)
	tap("USE")
	assert(city.canal.riding)
	for tick in 315: await physics_frame
	assert(not city.canal.riding and p.position.z<0.)
	await walk(X+26,-14)
	await walk(X+100,-14)
	await walk(X+100,-18)
	assert(city.canal.step==2)
	await walk(X+100,14)
	await walk(X+200,14)
	await walk(X+200,18)
	assert(city.canal.step==3)
	await open_city()
	assert(city.canal.step==3 and city.canal.enabled(1))
	await walk(X+8,32)
	assert(p.interact_aimed() and city.line.grid==0)
	await walk(X+4.6,32)
	await ride(0)
	await walk(X+24,-300)
	assert(p.interact_aimed() and city.line.machines==0)
	await walk(X-25,-300)
	assert(city.status().contains("Подстанция"))
	await walk(X-20,-300)
	assert(p.interact_aimed() and city.line.grid==1)
	await yard_visit(0,-300)
	await ride(1)
	await open_city()
	assert(city.line.grid==1 and city.canal.step==3)
	await walk(X+11.4,32)
	await ride(2)
	await walk(X-20,300)
	tap("USE")
	assert(city.line.grid==3)
	await yard_visit(1,300)
	# Leave the train in the south, then call it back without a passenger.
	demo.transit.toggle()
	var key := InputEventKey.new()
	key.keycode = KEY_T
	key.pressed = true
	demo.transit._input(key)
	assert(not demo.transit.opened)
	await walk(X+4.6,32)
	assert(p.interact_aimed() and city.line.moving() and not city.canal.riding)
	for tick in 620: await physics_frame
	assert(city.line.station==1 and not city.line.moving())
	await walk(X+8,32)
	tap("USE")
	assert(city.line.grid==7)
	await open_city()
	assert(city.canal.enabled(1) and city.canal.step==3)
	assert(city.line.grid==7 and city.status().contains("Сигнал передан"))
	assert(city.line.machines==3 and city.line.yards[0].running and city.line.yards[1].running)
	assert(city.travel(8) and city.line==null and city.chapter.ending=="send")
	assert(city.travel(0))
	clear_slot()
	print("PASS: Xinhai express, passenger, streaming, substations, remote call, signal and resume")
	quit()
