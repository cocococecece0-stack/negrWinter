extends SceneTree
## Use an empty XDG_DATA_HOME. No progress or choice flags are written by
## this runner. Long walks are shortened by repositioning only the test
## player at authored approaches. Rides and mechanisms run on game time.
var game
var p
var c
var pad
var ui
var story
var save
var clicks := 0
var flags := OS.get_cmdline_user_args()
var other := flags.has("--other")
var together := flags.has("--together")
var rate := 30 if flags.has("--hz30") else 60
var began := 0
var session := 0
var entries := 0

func _initialize():
	assert(flags.has("--story-test") and OS.get_environment("XDG_DATA_HOME").contains("campaign-"))
	Engine.physics_ticks_per_second = rate
	call_deferred("_run")

func frames(n:=3):
	for j in n: await process_frame

func finger(at: Vector2,down: bool,index:=6):
	var ev := InputEventScreenTouch.new()
	ev.index=index
	ev.pressed=down
	ev.position=at
	root.push_input(ev,true)

func tap(at: Vector2):
	clicks+=1
	finger(at,true)
	finger(at,false)
	await frames()

func button(key: String):
	assert(ui.regions.has(key),key+" "+str(ui.regions.keys()))
	await tap(ui.regions[key].get_center())

func sync():
	ui.sync()
	await frames(2)

func arrive(at: Vector3):
	if c.active: c.stream(at)
	p.position=at
	p.velocity=Vector3.ZERO
	await frames(6)
	await sync()

func aim(at: Vector3):
	var d: Vector3 = (at-p.camera.global_position).normalized()
	p.rotation.y = atan2(-d.x,-d.z)
	p.camera.rotation.x = asin(d.y)
	await sync()

func act(key: String):
	await sync()
	assert(ui.available(key),key+" "+str(p.position)+" "+ui.chart.door)
	await tap(pad.ACTIONS[key]*ui.size)

func enter():
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(4)
	var start = current_scene.ui.touch
	await tap(start.buttons[0][0].get_center())
	assert(current_scene.ui.menu=="map")
	for b in start.buttons:
		if b[1]==KEY_8:
			await tap(b[0].get_center())
			break
	await frames(5)
	bind()

func bind():
	game=current_scene
	p=game.player
	c=game.districts
	pad=game.get_node("TouchControls")
	ui=pad.overlay
	story=game.get_node("Campaign")
	save=story.memory
	entries+=1

func travel(id: int):
	if not game.transit.opened: game.transit.toggle()
	assert(game.transit.opened)
	game.transit.choose(id)
	await frames(7)
	assert(c.district==id and c.active and not game.transit.opened)
	await sync()

func meet(id: int):
	var actor = ui.book.person(id)
	assert(actor!=null)
	await arrive(actor.global_position+Vector3(0,1,-1.45))

func say(event: String, choice:=0, cancel_first:=false):
	await sync()
	print("OFFER ",event," at ",p.position," got ",story.cached.event," / ",story.cached.goal)
	assert(story.cached.event==event and ui.book.action=="OPEN_TICKET" and ui.case_box.has_area())
	var before: String = save.id()
	var lens: float = p.camera.fov
	await tap(ui.case_box.get_center())
	assert(paused and ui.sheet=="LINE" and not story.opened.is_empty())
	if cancel_first:
		await frames(5)
		await button("CLOSE")
		assert(not paused and is_equal_approx(lens,p.camera.fov) and save.id()==before and story.opened.is_empty())
		await sync()
		await tap(ui.case_box.get_center())
	await button("CH"+str(choice))
	if story.confirm>=0:
		assert(paused and save.id()==before)
		await button("KEEP")
	assert(not paused and ui.sheet=="" and story.opened.is_empty() and pad.touches.is_empty())
	if event!="visit" and save.id()!=before:
		print("EP ",before," ",Engine.get_physics_frames()-began," ticks @",rate," -> ",save.id())
		began = Engine.get_physics_frames()
	await sync()

func _north():
	assert(save.data.is_empty() and game.mission.stage==0 and not c.active)
	await say("spool",int(other),true)
	assert(game.get_node("Weather").mode==2)
	await arrive(Vector3(-2,1,-7))
	assert(game.mission.stage==1)
	await arrive(Vector3(-7,1,12))
	await aim(Vector3(-5,1.2,12))
	await act("USE")
	assert(game.mission.stage==2)
	await arrive(Vector3(-4.98,1,3))
	await aim(Vector3(-5.1,1.4,1))
	await act("BREAK")
	assert(game.mission.stage==3 and save.flag("gap"))
	await act("REWIND")
	assert(save.flag("restore") and game.structure.bodies.is_empty())
	await say("breach")
	for place in (["work","flat"] if other else ["flat","work"]):
		var door := Vector3(-15,1.3,-.5) if place=="flat" else Vector3(15,1.3,8.5)
		await arrive(door+Vector3(0,-.36,1.94))
		await aim(door)
		await act("USE")
		await arrive(door+Vector3(0,-.36,-2.))
		await say(place)
	await say("rooms",int(not other))
	await arrive(Vector3(-3.6,1,19))
	assert(game.mission.completed)
	await travel(0)
	await meet(0)
	await say("passenger",int(other),true)
	for district in [0,5 if other else 1,3]:
		if c.district!=district: await travel(district)
		await arrive(c.relay(district)+Vector3.UP)
		assert(c.signals&(1<<district))
	await say("receiver",1)
	assert(c.signals==255 and save.id()=="reader")

func _run():
	root.disable_3d=true
	await enter()
	session=Engine.get_physics_frames()
	began=session
	await _north()
	print("PASS prologue, collapse, real rewind, two rooms, witness, three signals, decoder and atlas")
	game.queue_free()
	await frames(8)
	quit()
