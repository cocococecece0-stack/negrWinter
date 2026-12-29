extends SceneTree
## Use the real v1 save reader and existing gameplay history. Isolated transient folder.
const KEY := "weather_v4_probe"
var demo
var climate
var world

func _initialize(): call_deferred("_run")

func _open(slot: String):
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.save_slot = slot
	root.add_child(demo)
	climate = demo.get_node("Climate")
	world = demo.world
	var prop := Node3D.new()
	demo.add_child(prop)
	world.register_object(KEY,prop)

func _run():
	root.disable_3d = true
	var slot := "climate_test_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id())
	_open(slot)
	var path: String = world._save_path()
	assert(not FileAccess.file_exists(path))
	for i in 4: await physics_frame
	var map = climate.contact.prints
	map.contact(Vector2(0.,19.),Vector2.RIGHT,1.)
	var age: float = climate.state.age
	var seed_before: int = world.progress.front_seed
	world.create_checkpoint()
	assert(world.events.is_empty())
	map.contact(Vector2(0.,19.6),Vector2.RIGHT,.7)
	for i in 10: climate._process(.5)
	assert(world.damage(KEY,12.))
	var cursor: float = climate.state.age
	climate.weather.set_weather(2)
	map.contact(Vector2(0.,20.2),Vector2.RIGHT,.7)
	for i in 28: climate._process(.5)
	assert(world.events.size()==1)
	assert(world.rewind_object(KEY))
	assert(is_equal_approx(climate.state.age,cursor) and climate.weather.mode==0)
	assert(map.last==2 and world.events.is_empty())
	world.restore_checkpoint()
	assert(is_equal_approx(climate.state.age,age) and map.last==1)
	assert(world.damage(KEY,8.))
	climate.weather.set_weather(2)
	for i in 25: climate._process(.5)
	var saved: float = climate.state.age
	assert(world.save_world())
	demo.free()
	_open(slot)
	assert(world.progress.front_seed==seed_before and is_equal_approx(climate.state.age,saved))
	assert(world.events.size()==1)
	world.rewind_sector()
	assert(world.events.is_empty() and is_equal_approx(climate.state.age,age))
	assert(climate.weather.mode==0 and world.states[KEY].health==100.)
	demo.free()
	# Legacy v1 slots need no environmental fields.
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"sector":"morozov_north_004","states":{},"events":[],
		"progress":{"weather":1}}))
	f.close()
	_open(slot)
	assert(climate.state.mode==1 and world.progress.front_seed==seed_before)
	assert(not climate.state.resume([0,1,0.]))
	world.rewind_sector()
	assert(world.events.is_empty() and climate.state.mode==1)
	demo.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("PASS v1 legacy slot, persisted seed, checkpoint, object, sector, local tracks and disk restart")
	quit()
