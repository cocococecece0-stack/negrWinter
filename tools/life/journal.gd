extends SceneTree
const World = preload("res://native/world_state.gd")
const Journal = preload("res://native/life/journal.gd")
var world = World.new()
var sector := 0
var order := []

func mark(action: StringName, event: Dictionary):
	if action==&"record": event[Journal.META] = {"sector":sector}

func _initialize():
	world.transient = true
	root.add_child(world)
	world.in_scope = func(event): return event.life_v1.sector==sector
	world.history_step.connect(mark)
	world.before_rewind.connect(func(_kind, _ids): order.append(1))
	world.after_rewind.connect(func(_kind, _ids): order.append(2))
	for key in ["west","east","shared"]:
		var node := Node3D.new()
		world.add_child(node)
		world.register_object(key,node)
	world.damage("west",2.)
	world.damage("shared",3.)
	sector = 8
	world.damage("shared",4.)
	world.damage("east",5.)
	sector = 0
	assert(not world.rewind_object("shared"))
	world.rewind_sector()
	assert(world.events.size()==3 and world.states.shared.health==93. and world.states.west.health==100.)
	sector = 8
	world.rewind_sector()
	assert(world.events.size()==1 and world.states.east.health==100. and world.states.shared.health==97.)
	sector = 0
	assert(world.rewind_object("shared"))
	assert(order==[1,2,1,2,1,2])
	world.create_checkpoint()
	for i in 640:
		assert(world.set_object_state("west",{"index":i}))
	assert(world.events.size()==world.history_limit)
	for i in world.history_limit: assert(world.rewind_object("west"))
	assert(not world.rewind_object("west") and world.states.west.index==639-world.history_limit)
	print("PASS scoped interleaving, cross-sector fence, event pairs, 640 writes, ",world.history_limit," local reversals")
	quit()
