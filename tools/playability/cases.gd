extends SceneTree
## Isolated save directory. Go through the title's atlas, then prime existing
## story prerequisites. Place only the test player at the interaction points.
var demo
var p
var city
var pad
var hud
var book
var swipes := 0
var taps := 0
func _initialize(): call_deferred("run")
func frames(n:=3):
	for i in n: await process_frame
func tap(pos: Vector2):
	taps+=1
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.pressed=down
		event.position=pos
		event.index=4
		root.push_input(event,true)
	await frames()
func button(key: String):
	print("TAP ",key," sheet ",hud.sheet," regions ",hud.regions.keys())
	assert(hud.regions.has(key))
	await tap(hud.regions[key].get_center())
func warp(at: Vector3):
	city.stream(at)
	p.position = at
	p.velocity = Vector3.ZERO
	await frames(6)
	hud.sync()
	await frames(2)
func action(key: String):
	hud.sync()
	await frames(2)
	print("ACTION ",book.index," ",p.position," ",key," ",book.tip," ",hud.chart.door," route=",hud.chart.route.size())
	if key=="USE":
		assert(hud.chart.door!="")
		await tap(pad.ACTIONS.USE*hud.size)
	else:
		assert(book.action==key and hud.case_box.has_area())
		await tap(hud.case_box.get_center())
func meet(id: int):
	var who = book.person(id)
	assert(who)
	await warp(who.global_position+Vector3(0,1,-1.45))
	await action("DIALOG")
	assert(paused and hud.sheet=="DIALOG" and p.touch_move==Vector2.ZERO)
	await button("ACCEPT0")
	assert(not paused and book.record(id).stage==1)
func collect():
	await action("TAKE")
	assert(paused and hud.sheet=="BAG" and book.record(book.index).stage==2)
	await button("READ")
	assert(not paused and book.record(book.index).stage==3)
func conclude():
	await action("MATCH")
	assert(paused and hud.sheet=="LOG" and book.record(book.index).stage==4)
	await button("CLOSE")
	print("CASE ",book.TITLES[book.index]," ",book.objective)
func run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--case-test"):
		quit(2)
		return
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames()
	var start = current_scene.ui.touch
	await tap(start.buttons[0][0].get_center())
	assert(current_scene.ui.menu=="map")
	for b in start.buttons:
		if b[1]==KEY_8:
			await tap(b[0].get_center())
			break
	demo=current_scene
	p=demo.player
	city=demo.districts
	pad=demo.get_node("TouchControls")
	hud=pad.overlay
	book=hud.book
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.transit.toggle()
	demo.transit.choose(0)
	await frames(7)
	await meet(0)
	await warp(city.relay(0)+Vector3.UP*.85)
	await collect()
	demo.world.create_checkpoint()
	assert(city.travel(1))
	await warp(city.relay(1)+Vector3.UP*.85)
	await conclude()
	await tap(pad.ACTIONS.LOG*hud.size)
	await button("UNDO")
	assert(book.record(0).stage==3)
	await conclude()
	city.signals=255
	demo.world.progress["relays"]=255
	assert(city.travel(8))
	await frames(8)
	await meet(1)
	var room = city.chapter.nearby_venue()
	await warp(room.to_global(Vector3(0,1,1.25)))
	await collect()
	for i in 4: await action("USE")
	assert(room.mode==4)
	await conclude()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3},true)
	assert(city.travel(9))
	await frames(6)
	await meet(2)
	await warp(Vector3(12026,1,34))
	await action("USE")
	await collect()
	await warp(Vector3(12011.4,1,32))
	await action("USE")
	assert(city.line.aboard)
	hud.sync()
	assert(hud.chart.aboard and not hud.available("JUMP"))
	await frames(ceili(city.line.TIME*60.)+6)
	assert(not city.line.aboard and city.line.station==2)
	await warp(Vector3(11980,1,300))
	await action("USE")
	await warp(Vector3(12024,1,300))
	await action("USE")
	await conclude()
	demo.world.progress["xinhai_grid"]=7
	assert(city.travel(10))
	await frames(6)
	await meet(3)
	await warp(Vector3(16000,1,87.5))
	await action("USE")
	await collect()
	await warp(Vector3(16000,1,12))
	await action("USE")
	await warp(Vector3(16000,1,-31))
	await action("USE")
	assert(city.night_city.court==1)
	await warp(Vector3(16100,1,87.5))
	await action("USE")
	await conclude()
	assert(demo.world.save_world())
	demo.queue_free()
	await frames()
	assert(change_scene_to_file("res://native/morozov_destructible_demo.tscn")==OK)
	await frames()
	book=current_scene.get_node("TouchControls").overlay.book
	for id in 4: assert(book.record(id).stage==4)
	current_scene.world.restore_checkpoint()
	assert(book.record(0).stage==3 and book.record(1).is_empty())
	print("CASES_PASS 4 stories, 4 items, read, archive/express/workshops, local rewind, reload and checkpoint. Touch pairs ",taps)
	current_scene.queue_free()
	await frames()
	quit()
