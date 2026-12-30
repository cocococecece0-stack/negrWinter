extends RefCounted
## The existing WorldState owns the only delta queue and save transaction.
## Story adapters may bind a small JSON dictionary, never a node or a callback.
signal changed(id: String, sector: int, value: Dictionary)
const META := "life_v1"
const ANCHORS := "decisions_v1"
const SNAP := "life_checkpoint_v1"
var climate
var world
var adapters := {}

func attach(node):
	climate = node
	world = node.scene.world
	world.in_scope = includes
	world.clearance = _free
	world.history_step.connect(_step)
	world.slot_loaded.connect(_loaded)

func _free(delta: Dictionary) -> bool:
	return preload("res://native/life/clearance.gd").fits(climate.scene,delta)

func sector() -> int:
	return climate.scene.districts.district

func includes(event: Dictionary) -> bool:
	var tag = event.get(META)
	if tag is Dictionary and (tag.get("sector") is float or tag.get("sector") is int):
		return tag.sector==sector()
	# v1 slots have no district tag. Resolve only known city keys/fronts.
	var id: String = event.object_id
	for i in 4:
		if id.begins_with("interior_v1/"+climate.clock.ZONES[i]+"/"):
			return (0 if i==0 else 7+i)==sector()
	var cursor = event.get("front_v4")
	if cursor is Array and not cursor.is_empty() and cursor[0] in [1,2,3]:
		return cursor[0]+7==sector()
	return sector()==0

func bind_scenario(id: String, snapshot: Callable, restore: Callable) -> bool:
	if id.is_empty() or adapters.has(id) or not snapshot.is_valid() or not restore.is_valid(): return false
	adapters[id] = [snapshot,restore]
	return true

func unbind_scenario(id: String):
	adapters.erase(id)

func commit_decision(id: String, choice: String) -> bool:
	if id.is_empty() or choice.is_empty(): return false
	var fixed = world.progress.get(ANCHORS,{})
	if not fixed is Dictionary or fixed.has(id): return false
	var updated: Dictionary = fixed.duplicate()
	updated[id] = choice
	var existed: bool = world.progress.has(ANCHORS)
	world.progress[ANCHORS] = updated
	if world.save_world(): return true
	if existed: world.progress[ANCHORS] = fixed
	else: world.progress.erase(ANCHORS)
	return false

func snapshot() -> Dictionary:
	var result := {}
	for id in adapters:
		if not adapters[id][0].is_valid(): continue
		var value = adapters[id][0].call()
		if not value is Dictionary: continue
		var encoded := JSON.stringify(value)
		if encoded.length()<=8192: result[id] = JSON.parse_string(encoded)
	return result

func _loaded():
	world.batch_depth += 1
	_reload()
	world.batch_depth -= 1

func _reload():
	climate.state = climate.Air.new()
	climate.state.bind(world.progress,world.save_slot)
	climate.clock.bind(world.progress,climate.state)
	climate.noctis_mode = climate.state.preset_for(3)
	climate.history.marks.clear()
	var city = climate.scene.districts
	if city.night_city: pass
	elif city.xinhai: city.line.sky.select(climate.state.preset_for(2))
	elif city.aurelia:
		city.chapter.daytime = world.progress.get("aurelia_day")==true
		city.chapter.lighting(world.progress.get("aurelia_night")==true,false)
		city.chapter.set_rain(world.progress.get("aurelia_rain")==true,false)
	else: climate.weather.set_weather(climate.state.preset_for(0))
	climate._process(0.)

func _step(action: StringName, event: Dictionary):
	match action:
		&"record":
			event[META] = {"sector":sector(),"time":climate.clock.seconds,"day":world.progress.get("aurelia_day")==true,
				"night":world.progress.get("aurelia_night")==true}
			changed.emit(event.object_id,sector(),event.after.duplicate(true))
		&"checkpoint":
			var values := {}
			for key in [climate.Air.KEY,climate.clock.KEY,"weather","aurelia_rain","aurelia_day","aurelia_night","cascades"]:
				if world.progress.has(key): values[key] = world.progress[key]
			event[SNAP] = {"values":values.duplicate(true),"scenarios":snapshot()}
		&"restore":
			var snap = event.get(SNAP)
			if not snap is Dictionary or not snap.get("values") is Dictionary: return
			var values: Dictionary = snap.values.duplicate(true)
			for key in [climate.Air.KEY,climate.clock.KEY,"weather","aurelia_rain","aurelia_day","aurelia_night","cascades"]:
				world.progress.erase(key)
				if values.has(key): world.progress[key] = values[key]
			climate.scene.structure.cascades = world.progress.get("cascades",{}).duplicate(true)
			var marks: Dictionary = climate.history.marks.duplicate()
			_reload()
			climate.history.marks = marks
			var scenarios = snap.get("scenarios")
			if not scenarios is Dictionary: return
			for id in scenarios:
				if not scenarios[id] is Dictionary or not adapters.has(id): continue
				if adapters[id][1].is_valid(): adapters[id][1].call(scenarios[id].duplicate(true))
