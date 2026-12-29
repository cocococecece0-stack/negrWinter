extends "res://native/tests/test_aurelia.gd"
## Deliberately never select or migrate a real campaign slot.
var slot: String
var stream
var door := "morozov/north/demo/flat01/door"

func start():
	demo = Demo.instantiate()
	demo.sandbox_run = true
	demo.save_slot = slot
	root.add_child(demo)
	demo.world.save_slot = slot
	p = demo.player
	stream = p.interior_world
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.world.transient = false

func ticks(count: int):
	for i in count: await physics_frame

func enter_flat():
	p.position = Vector3(-13.2,1.,-2.9)
	p.velocity = Vector3.ZERO
	await ticks(18)
	assert(stream.zone=="morozov/flat01" and stream.inside)

func act(i: int):
	var f = stream.active
	p.camera.look_at(f.to_global(f.point(i)))
	assert(f.aim(p)==i)
	tap("USE")
	await ticks(32)

func _run():
	slot = "interior_qa_"+str(Time.get_ticks_usec())
	start()
	var world = demo.world
	var path = world._save_path()
	assert(path.contains(slot))
	world.create_checkpoint()
	assert(world.load_world())
	assert(demo.interiors.interact(door))
	await enter_flat()
	var key: String = stream.active.key
	for action in stream.active.ACTIONS: assert(not world.states.has(key+action))
	for i in 3: await act(i)
	await act(2)
	assert(stream.active.inspected and not stream.active.target[2])
	assert(world.events.size()==5)
	assert(demo.interiors.interact("morozov/north/demo/power/main"))
	await ticks(16)
	assert(not stream.active.bulb.visible and stream.active.target[1])
	assert(world.rewind_object("morozov/north/demo/power/main"))
	await ticks(16)
	assert(stream.active.bulb.visible)
	for j in 3:
		p.position = Vector3(0,1,17)
		await ticks(4)
		assert(stream.active==null and not world.objects.has(key+"lamp"))
		await enter_flat()
		assert(world.objects.has(key+"drawer") and stream.active.inspected)
		assert(stream.active.slide.position.z>.31 and stream.active.bulb.visible)
	assert(world.events.size()==5 and world.save_world())
	demo.free()
	await ticks(2)
	start()
	world = demo.world
	assert(world.load_world())
	await enter_flat()
	assert(world.events.size()==5)
	assert(stream.active.inspected and stream.active.slide.position.z>.31 and stream.active.bulb.visible)
	assert(world.rewind_object(key+"study"))
	await ticks(32)
	assert(stream.active.target[2] and stream.active.inspected)
	world.rewind_sector()
	await ticks(34)
	assert(not stream.active.target.has(true) and not stream.active.inspected)
	assert(world.events.is_empty() and stream.active.slide.position.z==0.)
	await act(0)
	world.restore_checkpoint()
	await ticks(34)
	assert(not stream.active.target.has(true) and world.events.is_empty())
	demo.free()
	for suffix in ["",".bak",".tmp"]: DirAccess.remove_absolute(path+suffix)
	print("INTERIOR_STATE_PASS 3 remounts, fresh entrypoint, save, load, power, local, sector, checkpoint")
	quit()
