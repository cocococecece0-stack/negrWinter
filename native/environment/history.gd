extends RefCounted
## Coupled only to gameplay cursors. Rewind the local front, never load a city
## or replay old thunder. Eight local pressure snapshots stay out of save JSON.
const KEY := "front_v4"
const CAP := 8
var climate
var world
var marks := {}

func connect_world(node):
	climate = node
	world = node.scene.world
	world.history_step.connect(_step)

func disconnect_world():
	if is_instance_valid(world) and world.history_step.is_connected(_step):
		world.history_step.disconnect(_step)
	marks.clear()

func _mark(id: int):
	var map = climate.contact.prints
	if climate.state.region!=0: return
	if marks.size()>=CAP: marks.erase(marks.keys()[0])
	marks[id] = [map.stamp.duplicate(),map.depths.duplicate(),map.last,map.next,map.soles.duplicate()]

func _local(id: int):
	var surface = climate.contact
	surface.reset()
	climate.spray.hide()
	climate.get_node("PropResponse").reset()
	for voice in climate.sound.spatial: voice.stop()
	climate.daylight.thunder_left = -1.
	if surface.region==2: surface.wakes.clear(climate.scene.districts.canal.water)
	if surface.region!=0: return
	var map = surface.prints
	map.clear()
	if not marks.has(id): return
	var saved: Array = marks[id]
	map.stamp = saved[0].duplicate()
	map.depths = saved[1].duplicate()
	map.last = saved[2]
	map.next = saved[3]
	map.soles = saved[4].duplicate()

func _step(action: StringName, record: Dictionary):
	var air = climate.state
	if air.region<0: return
	var city = climate.scene.districts
	var region := 3 if city.night_city else (2 if city.xinhai else (1 if city.aurelia else 0))
	if region!=air.region: return
	if action in [&"record",&"checkpoint"]:
		if action==&"checkpoint": marks.clear()
		record[KEY] = air.cursor()
		var plan:Dictionary=air.records[region]
		if plan.has("manual_slot"):record["weather_manual_v6"]=plan.manual_slot
		else:record.erase("weather_manual_v6")
		_mark(int(record.get("id",0)))
		return
	if action==&"object":
		var id: String = record.object_id
		if id.begins_with("interior_v1/") or id.begins_with("meeting_v1/") or id.begins_with("field_notes/"):
			return
		# A local correction must not drag later unrelated weather/contacts back.
		for i in range(world.events.size()-1,-1,-1):
			var later: Dictionary = world.events[i]
			if later.id==record.id: break
			if climate.journal.includes(later): return
	_local(int(record.get("id",-1 if action==&"sector" else 0)))
	if not air.resume(record.get(KEY)): return
	var parcel:Dictionary=air.records[region]
	parcel.erase("manual_slot")
	if record.get("weather_manual_v6",-1)==climate.forecast.serial and climate.forecast.serial>=0:
		parcel.manual_slot=climate.forecast.serial
	# Apply the existing switches before the parent writes its one save.
	# WorldState coalesces saves requested by weather listeners.
	match region:
		0: climate.weather.set_weather(air.mode)
		1:
			var tag = record.get("life_v1")
			if tag is Dictionary:
				world.progress.aurelia_day = tag.get("day")==true
				world.progress.aurelia_night = tag.get("night")==true
				city.chapter.daytime = world.progress.aurelia_day
				city.chapter.lighting(world.progress.aurelia_night,false)
			city.chapter.set_rain(air.mode==1,false)
			world.progress["aurelia_rain"] = air.mode==1
		2: city.line.sky.select(air.mode)
		3: climate.noctis_mode = air.mode
	climate.daylight.district = -1
	climate.restoring_front=true
	climate._process(0.)
	climate.restoring_front=false
	climate.daylight.thunder_left = -1.
