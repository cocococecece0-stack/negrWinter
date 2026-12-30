extends SceneTree
const E = preload("res://native/campaign/episodes.gd")
const M = preload("res://native/campaign/memory.gd")
const L = preload("res://native/campaign/lines.gd")
func _initialize():
	const EN=preload("res://native/campaign/english.gd")
	for key in E.CHOICES:
		assert(EN.ACTIONS.has(key) and EN.ACTIONS[key].size()==E.CHOICES[key].size())
		if key=="rescue": continue
		assert(L.LINES.has(key) and E.PEOPLE.has(L.LINES[key][0]))
		assert(L.text(key).length()>8 and L.text(key,"en").length()>8)
	var world = preload("res://native/world_state.gd").new()
	world.transient = true
	world.progress["relays"] = 3
	var book := M.new()
	book.attach(world)
	assert(not book.decide("rift",1,"rift"))
	for id in E.ORDER:
		assert(book.id()==id)
		if id=="peal":
			assert(book.decide(id,0,id) and book.id()=="peal" and book.data.sequence==0)
			for beat in [2,1]: assert(book.decide(id,beat,id))
		if id=="answer": assert(book.decide("stay",0,"stay"))
		if id=="rift":
			assert(not book.decide(id,2,id))
			assert(book.checkpoint(id,1))
		var answer := 1 if id in ["receiver","rift","press"] else 0
		assert(book.decide(id,answer,id))
		assert(not book.decide(id,answer,id))
		world.progress = JSON.parse_string(JSON.stringify(world.progress))
		book = M.new()
		book.attach(world)
	assert(book.ending()=="stay" and book.id()=="free" and book.data.log.size()==20)
	assert(world.events.is_empty() and world.progress.relays==3)
	for field in ["schema","log","sequence","trust","choices","paths","episode","flags"]:
		var broken: Dictionary = book.data.duplicate(true)
		broken[field] = ["damaged"]
		assert(not M.valid(broken),field)
	var old: Dictionary = book.data.duplicate(true)
	old.erase("schema")
	assert(M.valid(old))
	old.choices.rift = "2"
	assert(not M.valid(old))
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-"))
	world.transient = false
	world.save_slot = "ticket_guard_test"
	world.progress[M.KEY] = old
	assert(world.save_world())
	var path: String = world._save_path()
	var original := FileAccess.get_file_as_string(path)
	preload("res://native/campaign/slots.gd").protect(world)
	book = M.new()
	book.attach(world)
	assert(book.locked and world.transient and not book.decide("spool",0,"spool"))
	world.progress.clear()
	assert(world.save_world() and FileAccess.get_file_as_string(path)==original)
	world.free()
	print("PASS ledger order, choice guard, symbol retry, protected route, JSON and EN/RU keys")
	quit()
