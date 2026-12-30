extends SceneTree
## Use the same fresh XDG_DATA_HOME in two different processes. Launch the
## writer with an absolute -s path on the frozen PR112 checkout, then the reader
## from this branch. No fabricated JSON, copying between slots or migration.
const Session=preload("res://native/interface/session.gd")
const PLACE=["Северная 12",Vector2(0,-7),"place",0]
func _initialize(): call_deferred("run")
func frames():
	for i in 9: await process_frame

func run():
	var args:=OS.get_cmdline_user_args()
	assert("--disposable" in args and not OS.get_environment("XDG_DATA_HOME").is_empty())
	var write:bool="--writer" in args
	root.disable_3d=true
	if write: assert(Session.vacant()==0)
	assert(Session.select(2))
	assert(Session.expedition(self)==OK)
	await frames()
	var game=current_scene
	var field=game.get_node("TouchControls").overlay
	if write:
		game.mission._set_stage(3)
		game.mission._process(.016)
		game.transit.toggle()
		game.transit.choose(0)
		await frames()
	assert(game.save_slot=="slot_03" and game.mission.completed and game.districts.active)
	field.sync()
	field.open("ATLAS")
	await frames()
	if write:
		field.choose("HOME")
		field.atlas.selected=PLACE.duplicate()
		field.atlas.chosen_city=0
		field.choose("STAR")
		field.choose("GO")
	assert(field.atlas.saved("fav").count(PLACE)==1)
	assert(field.chart.pin==PLACE[1])
	assert(game.world.progress[field.chart.pin_key]==[0.,-7.])
	field.close()
	assert(not paused and game.world.save_world())
	print("CARRY ",args[-1]," ",("WRITE" if write else "READ")," ",game.save_slot," ",field.chart.pin_key," ",field.chart.pin)
	if not write:
		assert(Session.select(3))
		assert(Session.expedition(self)==OK)
		await frames()
		field=current_scene.get_node("TouchControls").overlay
		field.open("ATLAS")
		await frames()
		assert(current_scene.save_slot=="slot_04")
		assert(field.atlas.saved("fav").is_empty() and not field.chart.pin.is_finite())
		field.close()
		print("ISOLATION_PASS untouched fourth slot")
	current_scene.queue_free()
	await frames()
	quit()
