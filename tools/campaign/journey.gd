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
var keys := 0
var flags := OS.get_cmdline_user_args()
var keyboard := flags.has("--keys")
var deep := flags.has("--deep")
var other := flags.has("--other")
var recover := flags.has("--recover")
var together := flags.has("--together") or recover
var walk := flags.has("--walk")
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

func press(code: int):
	keys+=1
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode=code
		ev.physical_keycode=code
		ev.pressed=down
		root.push_input(ev,true)
	await frames()

func button(key: String):
	assert(ui.regions.has(key),key+" "+str(ui.regions.keys()))
	var codes := {"CH0":KEY_1,"CH1":KEY_2,"CH2":KEY_3,"CLOSE":KEY_ESCAPE,"KEEP":KEY_ENTER}
	if keyboard and codes.has(key): await press(codes[key])
	else: await tap(ui.regions[key].get_center())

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
	if keyboard: await press({"USE":KEY_E,"REWIND":KEY_R,"BREAK":KEY_F,"VIEW":KEY_X,"LOG":KEY_J}[key])
	else: await tap(pad.ACTIONS[key]*ui.size)

func enter(resume:=false):
	if resume:
		game.return_to_city()
	else: assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(4)
	if keyboard:
		await press(KEY_M)
		assert(current_scene.ui.menu=="map")
		await press(KEY_8)
		await frames(5)
		bind()
		return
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
	if not game.transit.opened:
		if keyboard: await press(KEY_M)
		elif c.active: await act("SKY")
		else: await tap(game.get_node("MissionHUD").explore_label.get_global_rect().get_center())
	assert(game.transit.opened)
	if keyboard: await press(KEY_N if id==10 else KEY_0 if id==9 else KEY_1+id)
	else: await tap(game.transit.entries[id].get_global_rect().get_center())
	await frames(7)
	assert(c.district==id and c.active and not game.transit.opened)
	await sync()

func reopen():
	var old: Dictionary = save.data.duplicate(true)
	var mark: int = c.district if c.active else -1
	assert(game.world.save_world())
	await enter(true)
	assert(JSON.parse_string(JSON.stringify(old))==JSON.parse_string(JSON.stringify(save.data)))
	if mark>=0: await travel(mark)
	print("RELOAD ",save.id()," district=",mark," slot=",game.save_slot)

func backtrack(local: int, earlier: int):
	var count: int = save.data.log.size()
	for i in 2:
		await travel(earlier)
		await travel(local)
		assert(save.data.log.size()==count and story.opened.is_empty())
	print("REVISIT ",local," via ",earlier," twice")

func switch_to(number: int):
	await act("LOG")
	await button("TICKET")
	await button("SLOTS")
	await button("SL"+str(number))
	await button("LOAD_TICKET")
	await frames(7)
	bind()
	assert(game.save_slot==ui.book.Slots.KEYS[number])

func audit():
	var conclusion: String = save.ending()
	await reopen()
	for i in [3,2,1,0]:
		if i!=3: await travel(0 if i==0 else i+7)
		await meet(i)
		var line: String = story.cached.line
		assert(story.L.LINES[line][0]==["semyon","vera","jun","ruta"][i])
		await say("visit",0,true)
		assert(save.ending()==conclusion and save.flag("visit_"+str(i)))
		assert(story.cached.line.begins_with("again_"))
	await switch_to(1)
	assert(save.data.is_empty() and not c.active and not game.mission.completed)
	await say("spool",1)
	await switch_to(2)
	assert(save.data.is_empty() and game.save_slot=="ticket_03")
	await switch_to(0)
	assert(save.id()=="free" and save.ending()==conclusion)
	await travel(0)
	print("SLOTS independent, all four afterwords, restored ",conclusion)

func meet(id: int):
	var actor = ui.book.person(id)
	assert(actor!=null)
	for side in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
		await arrive(actor.global_position+Vector3.UP+side*1.45)
		if story.cached.actor==actor: return
	assert(false,"No clear approach for "+str(id))

func extra():
	if keyboard: await press(KEY_Y)
	else: await tap(ui.case_box.get_center())

# --disable-render-loop keeps the long transit intervals inexpensive on
# software Vulkan. Draw only named live views. No texture readback or capture.
func draw_live(event: String):
	if not flags.has("--draw-live") or event not in ["under","listen","beacon","peal","answer","credits"]: return
	if event=="peal" and save.data.sequence!=1: return
	assert(RenderingServer.get_current_rendering_method()=="mobile")
	root.disable_3d=false
	for i in 3: RenderingServer.force_draw(false)
	var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prim := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	print("LIVE ",event," ",RenderingServer.get_video_adapter_name()," draws=",draws," prim=",prim)
	assert(draws>0 and prim>0)
	root.disable_3d=true

func say(event: String, choice:=0, cancel_first:=false):
	await sync()
	print("OFFER ",event," at ",p.position," got ",story.cached.event," / ",story.cached.goal)
	assert(story.cached.event==event and ui.book.action=="OPEN_TICKET" and ui.case_box.has_area())
	draw_live(event)
	var frozen := JSON.stringify(save.data)
	var before: String = save.id()
	var lens: float = p.camera.fov
	if event in ["archive","rift"]:
		if deep:
			var start: Vector2=ui.size*pad.ACTIONS.USE
			finger(start,true,5)
			var moved:=InputEventScreenDrag.new()
			moved.index=5
			moved.position=start+Vector2(55,0)
			moved.relative=Vector2(55,0)
			root.push_input(moved,true)
			finger(start,false,5)
			await frames()
			assert(not paused and save.id()==before and story.opened.is_empty())
			assert(frozen==JSON.stringify(save.data))
		await act("USE")
	else: await extra()
	assert(paused and ui.sheet=="LINE" and not story.opened.is_empty())
	if cancel_first:
		await frames(5)
		await button("CLOSE")
		assert(not paused and is_equal_approx(lens,p.camera.fov) and save.id()==before and story.opened.is_empty())
		await sync()
		await extra()
	if event in ["window","compare"]:
		assert(ui.book.inspection.kind==event)
		await button("CH2")
		assert(ui.book.inspection.tried and frozen==JSON.stringify(save.data))
		await button("CH1" if event=="window" else "CH0")
		await button("CH2")
		assert(ui.book.inspection.kind=="" and frozen==JSON.stringify(save.data))
	await button("CH"+str(choice))
	if story.confirm>=0:
		assert(paused and save.id()==before and frozen==JSON.stringify(save.data))
		if cancel_first and not keyboard:
			await button("NO")
			assert(story.confirm<0 and frozen==JSON.stringify(save.data))
			await button("CH"+str(choice))
		if event in ["archive","rift","shift","passenger"]:
			await frames(ceili(.36*rate))
		await button("KEEP")
	assert(not paused and ui.sheet=="" and story.opened.is_empty() and pad.touches.is_empty())
	if event!="visit" and save.id()!=before:
		print("EP ",before," ",Engine.get_physics_frames()-began," ticks @",rate," -> ",save.id())
		began = Engine.get_physics_frames()
	await sync()

func _north():
	assert(save.data.is_empty() and game.mission.stage==0 and not c.active)
	if deep and not keyboard:
		assert(not story.begin("rift"))
		await act("VIEW")
		assert(p.shoulder.enabled)
		await sync()
		var stick: Vector2 = ui.stick_pos+Vector2(48,10)
		finger(stick,true,1)
		finger(ui.size*.5,true,2)
		finger(pad.ACTIONS.RUN*ui.size,true,3)
		assert(pad.touches.size()==3 and p.touch_sprint and p.touch_move.length()>.1)
		await extra()
		assert(paused and pad.touches.is_empty() and p.touch_move==Vector2.ZERO and not p.touch_sprint)
		for j in [1,2,3]: finger(stick,false,j)
		await button("CH1")
		assert(story.confirm==1)
		await button("NO")
		await button("CLOSE")
		assert(not paused and save.data.is_empty())
		await act("VIEW")
		assert(not p.shoulder.enabled)
	if other and deep:
		await extra()
		await button("LANG")
		await button("LENS")
		await frames(18)
		assert(ui.book.steady and ui.book.language=="en" and story.snapshot("en").answers[0]=="Knock twice")
		assert(is_equal_approx(p.camera.fov,story.fov))
		await button("CLOSE")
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
	if deep:
		await aim(Vector3(2,1,7))
		assert(story.cached.event=="")
		await aim(Vector3(-5.1,1.4,1))
	await say("under")
	if recover:
		await act("PAUSE")
		await button("SECTOR")
		await button("YES")
		assert(save.flag("under") and game.world.events.is_empty())
	else: await act("REWIND")
	assert(save.flag("restore") and game.structure.bodies.is_empty())
	await say("breach")
	if deep:
		await reopen()
		assert(save.flag("restore") and game.mission.stage==3)
	var rooms := ["work","flat"] if other else ["flat","work"]
	if recover: rooms.push_front("shop")
	for place in rooms:
		var door := Vector3(-15,1.3,-.5) if place=="flat" else Vector3(15,1.3,8.5)
		if place=="shop": door=Vector3(15,1.3,-.5)
		await arrive(door+Vector3(0,-.36,1.94))
		await aim(door)
		await act("USE")
		await arrive(door+Vector3(0,-.36,-2.))
		var desk = p.interior_world.active
		var part := 0 if place=="flat" else 2
		assert(story.cached.event=="")
		await arrive(desk.to_global(Vector3(0,1,1.52)))
		await aim(desk.to_global(desk.point(part)))
		assert(desk.aim(p)==part)
		await act("USE")
		assert(desk.target[part])
		await say(place)
		await frames(ceili(rate*.5))
		await aim(desk.to_global(desk.point(part)))
		assert(desk.aim(p)==part)
		await act("REWIND")
		assert(not desk.target[part] and save.flag(place))
	await say("rooms",int(not other))
	await arrive(Vector3(-3.6,1,19))
	assert(game.mission.completed)
	await travel(0)
	await arrive(Vector3(-12.1,1,28.55))
	await aim(Vector3(-13.44,.72,27.216))
	await say("window")
	await meet(0)
	if deep:
		await sync()
		await extra()
		assert(paused)
		p.position+=Vector3.RIGHT*6.
		await frames(4)
		assert(not paused and story.opened.is_empty() and save.id()=="passenger")
		await meet(0)
	await say("passenger",2 if recover else int(other),true)
	for district in [0,5 if other else 1,3]:
		if c.district!=district: await travel(district)
		await arrive(c.relay(district)+Vector3.UP)
		assert(c.signals&(1<<district))
	if deep:
		await sync()
		await extra()
		await button("CH0")
		assert(paused and story.confirm==-1 and not story.hint.is_empty())
		await button("CLOSE")
	await say("receiver",1)
	assert(c.signals==255 and save.id()=="reader")

func _run():
	root.disable_3d=true
	await enter()
	session=Engine.get_physics_frames()
	began=session
	if flags.has("--split"):
		# No fixture, restore only the previous process's autosaved world.
		var entry: String=save.id()
		match entry:
			"spool": await _north()
			"reader": await _capital()
			"lantern": await _canal()
			"press": await _bells()
			_: assert(false,"unexpected phase "+entry)
		assert(save.id()=={"spool":"reader","reader":"lantern","lantern":"press","press":"free"}[entry])
		print("PASS act ",entry," -> ",save.id()," log=",save.data.log.size()," ending=",save.ending())
		game.queue_free()
		for i in 12:
			RenderingServer.force_draw(false)
			await process_frame
		quit()
		return
	await _north()
	if deep:
		await backtrack(3,0)
		await reopen()
	await _capital()
	if deep:
		await backtrack(8,3)
		await reopen()
	await _canal()
	if deep:
		await backtrack(9,8)
		await reopen()
	await _bells()
	if deep: await audit()
	assert(save.id()=="free")
	print("PASS main.tscn ",save.ending()," rate=",rate," touches=",clicks," keys=",keys," loads=",entries," ticks=",Engine.get_physics_frames()-session)
	game.queue_free()
	await frames(8)
	quit()

func _capital():
	await travel(8)
	await meet(1)
	await say("reader",int(other),true)
	var a = c.chapter
	await arrive(a.HUB+a.exchange.ENTRY)
	await act("USE")
	assert(a.direction==a.exchange.RIDING)
	for tick in rate*52:
		if a.clock-a.exchange.arrival>(18. if other else 6.4): break
		await process_frame
	assert(save.flag("on_air"))
	if deep:
		assert(story.aisle.active)
		var local: Vector3=p.global_basis.inverse()*Vector3.BACK
		var swipe:=InputEventScreenDrag.new()
		swipe.index=3
		swipe.position=ui.stick_pos+Vector2(local.x,local.z)*pad.stick_radius(ui.size)
		finger(ui.stick_pos,true,3)
		root.push_input(swipe,true)
		await frames(rate)
		finger(ui.stick_pos,false,3)
		await tap(ui.size*pad.ACTIONS.USE)
		await frames(rate)
		assert(story.aisle.sit>.99 and story.aisle.sitting)
		var saved_seat: Vector3=a.exchange.interior.to_local(p.global_position)
		await reopen()
		a=c.chapter
		assert(a.direction==a.exchange.RIDING and save.id()=="coach")
		assert(story.aisle.sitting and story.aisle.sit>.99)
		assert(a.exchange.interior.to_local(p.global_position).distance_to(saved_seat)<.05)
		print("RESUME bench at ",saved_seat)
	if recover:
		assert(story.cached.event=="listen")
		for tick in rate*39:
			if a.direction==0: break
			await process_frame
		await sync()
		assert(a.direction==0 and story.cached.line=="echo" and save.id()=="coach")
		print("MISSED coach recovered from the door speaker")
	await say("listen")
	if other: await say("late")
	else: await say("coach",1,true)
	for tick in rate*32:
		if a.direction==0: break
		await process_frame
	assert(a.direction==0)
	if other:
		await arrive(story.GALLERY)
		var model = a.nearby_gallery()
		assert(model and model.exhibit==0)
		for i in 3: await act("USE")
		assert(model.exhibit==3)
		await say("model")
		await arrive(Vector3(8000,1,43))
	if recover:
		await arrive(a.HUB+a.STOPS[1])
		var cafe = a.nearby_venue()
		assert(cafe and cafe.district==1)
		await arrive(cafe.to_global(Vector3(0,1,1.25)))
		await say("coffee")
		await arrive(a.HUB+a.STOPS[0])
	var room = a.nearby_venue()
	assert(room!=null)
	await arrive(room.to_global(Vector3(0,1,1.25)))
	for i in (5 if other else 4): await act("USE")
	await say("compare",1,true)
	await say("catalogue",int(together and not recover))
	await _roof(a)

func _roof(a):
	if a.stage==0: await arrive(c.relay(8)+Vector3.UP)
	assert(a.stage==1)
	if c.seconds>0.: await frames(ceili(c.seconds*rate)+5)
	await arrive(a.HUB+a.LIFT)
	await act("USE")
	await frames(rate*5+10)
	assert(a.stage==2)
	await arrive(a.HUB+a.ARCHIVE)
	var private := other and not recover
	await say("archive",int(private),true)
	assert(a.stage==3 and a.ending==("rewind" if private else "send"))
	assert(story.cached.event=="source" and story.cached.line==("sealed" if private else "sent"))
	await say("source")

func _stop(x: float,z: float):
	await arrive(Vector3(x,1,z))
	await act("USE")

func _ride(x: float,z: float):
	await _stop(x,z)
	assert(c.line.aboard)
	await frames(ceili(c.line.TIME*rate)+8)
	assert(not c.line.aboard and not c.canal.riding)

func _canal():
	await travel(9)
	if other: await _stop(12026,34)
	await meet(2)
	var two := (other or together) and not recover
	await say("lantern",int(two))
	var port = c.canal.port(c)
	await arrive(port.to_global(Vector3(0,.81,12.*port.bank)))
	await act("USE")
	assert(port.aboard)
	if not other and not walk: await say("water")
	await frames(ceili(port.DURATION*.38*rate))
	assert(story.companion and story.companion.get_parent()==port)
	if not recover: await say("beacon")
	if deep:
		await reopen()
		port=c.canal.port(c)
		assert(port.aboard and save.flag("beacon"))
	await frames(ceili(port.DURATION*.65*rate)+8)
	if recover:
		await sync()
		assert(not save.flag("beacon") and story.cached.line=="shore")
		await say("beacon")
		print("MISSED ferry recovered on the correct bank")
	assert(story.companion.landed and story.companion.position.z*port.from_side>=11.9)
	if deep:
		var pier: Vector3=p.position
		await arrive(pier+Vector3.RIGHT*6)
		assert(story.cached.event!="signal")
		await arrive(pier)
		await extra()
		await button("CH"+str(int(not two)))
		assert(paused and not save.flag("signal") and story.confirm<0)
		await button("CLOSE")
	await say("signal",int(two))
	assert(not c.canal.riding and save.flag("afloat"))
	await say("crossing",int(other))
	for i in 3:
		if c.canal.step==3: break
		var before: int = c.canal.step
		await arrive(c.canal.target()+Vector3.UP)
		assert(c.canal.step==before+1)
	var yard := not other
	var z := 300. if yard else -300.
	await _stop(12011.4 if yard else 12004.6,32)
	assert(c.line.aboard)
	await frames(2*rate)
	await say("express",int(not yard if recover else yard))
	if deep:
		await reopen()
		assert(c.line.aboard and save.id()=="shift")
	await frames(ceili(c.line.TIME*rate)+4)
	assert(not c.line.aboard)
	assert(save.data.flags.arrival==(2 if yard else 1))
	await _stop(11980,z)
	if recover:
		assert(c.line.grid!=save.data.paths.first)
		await say("lost")
	else: assert(c.line.grid==save.data.paths.first)
	await _stop(12024,z)
	if not recover:
		assert(c.line.machines==save.data.paths.first)
		await say("rescue")
	await _ride(12004.6,z)
	await _ride(12004.6 if yard else 12011.4,32)
	await _stop(11980,-z)
	assert(c.line.grid==3)
	if recover:
		await _stop(12024,-z)
		assert(c.line.machines==3)
		await say("rescue")
	await _ride(12004.6,-z)
	await _stop(12008,32)
	assert(c.line.grid==7)
	await say("shift",int(together))
	assert(c.noctis_open())

func _bells():
	await travel(10)
	if deep: await backtrack(10,9)
	var n = c.night_city
	for j in 3:
		await _stop(16000+100*j,87.5)
		assert(n.streets.bits&(1<<j))
		if j<2:
			await _stop(16000 if j==0 else 16089,12 if j==0 else 18)
			await _stop(16000+100*j,-31)
			assert(n.court==j+1)
	if walk:
		assert(not save.flag("water") and not save.harmony())
		await accompany(n.streets)
		assert(save.flag("walk") and not save.flag("water") and save.harmony())
		print("BRIDGE third frequency without the ferry witness")
	for j in [2,1,0]:
		await _stop(16000+100*j,87.5)
		assert(n.streets.delivery==3-j)
	await say("ink")
	await meet(3)
	await say("press",int(not other))
	await _stop(16000,-31)
	assert(n.court==1)
	var t = n.tower
	await arrive(t.to_global(t.LAND+Vector3.UP))
	await act("USE")
	if deep:
		await frames(rate*2)
		assert(t.riding)
		await reopen()
		n=c.night_city
		t=n.tower
		assert(t.riding and t.elapsed>=1.9 and save.id()=="mirror")
	await frames(rate*6+12)
	assert(p.position.y>30.)
	for where in [t.ARCHIVE,t.DOME,t.DOME]:
		await arrive(t.to_global(where+Vector3.UP))
		await act("USE")
	assert(t.bits==3)
	await say("mirror")
	if not other:
		await arrive(t.to_global(t.ARCHIVE+Vector3.UP))
		await say("letter")
	await arrive(t.to_global(t.BELL+Vector3.UP))
	await act("USE")
	assert(t.bits==7)
	await arrive(story.strike_point(t,0 if other else 2))
	await say("peal",2 if other else 0)
	assert(save.id()=="peal" and save.data.sequence==0)
	for i in ([0,1,2] if other else [2,1,0]):
		await arrive(story.strike_point(t,i))
		await say("peal",i)
	assert(story.cues.pattern=="empty")
	await arrive(t.to_global(t.LAND+Vector3.UP*33.))
	await act("USE")
	await frames(rate*6+12)
	assert(p.position.y<3.)
	await _stop(16100,-31)
	assert(n.court==2)
	await _stop(16211,10)
	await arrive(Vector3(16200,1,-31))
	if recover:
		assert(other and not save.harmony() and save.trust("jun")<=0 and save.trust("vera")<=0)
		await extra()
		assert(story.answers().size()==2 and not story.answer(2,true))
		await button("CLOSE")
		var choices: Dictionary=save.data.choices.duplicate()
		await travel(8)
		await meet(1)
		await say("amend")
		await travel(9)
		await meet(2)
		await say("count")
		assert(not save.harmony() and save.trust("vera")>0 and save.trust("jun")>0)
		var pier = c.canal.port(c)
		await arrive(pier.to_global(Vector3(0,.81,12.*pier.from_side)))
		await act("USE")
		await say("water")
		await frames(rate*5)
		assert(save.harmony())
		for event in choices: assert(save.pick(event)==choices[event])
		await travel(10)
		n = c.night_city
		for j in 2:
			if n.court==j: await _stop(16000+100*j,-31)
		await arrive(Vector3(16200,1,-31))
		print("REPAIRED trust and water without altering the confirmed choices")
	assert(n.progress==3 and save.harmony()==together)
	if not together:
		await extra()
		assert(story.answers().size()==2 and not ui.regions.has("CH2"))
		assert(not story.answer(2,true) and save.pick("rift")==-1)
		await button("CLOSE")
	await say("rift",2 if together else int(other),true)
	assert(n.progress==4 and save.ending()==("chorus" if together else ("stay" if other else "depart")))
	if deep:
		await reopen()
		n = c.night_city
		assert(n.progress==4 and save.data.checkpoint.event=="rift")
	await say(save.ending())
	if together:
		await _stop(16200,38)
		assert(n.court==1)
		t = n.tower
		await arrive(t.to_global(t.LAND+Vector3.UP))
		await act("USE")
		await frames(rate*6+10)
		await arrive(t.to_global(t.WEST+Vector3.UP))
		await act("USE")
		assert(p.position.y>60.)
		await arrive(t.to_global(t.ROOF+Vector3(0,1,-6)))
		await act("USE")
		assert(t.bits==15)
	elif other:
		await travel(0)
		await arrive(Vector3(-7,1,12))
		await aim(Vector3(-5,1.2,12))
		await act("USE")
		await arrive(Vector3(-15,.94,-2.5))
		assert(p.interior_world.inside)
		var table = p.interior_world.active
		assert(table.seat!=null and story.cached.event!="answer")
		await arrive(table.to_global(Vector3(0,1,1.52)))
		await aim(table.seat.global_position+Vector3.UP*.32)
		assert(table.aim(p)==4)
		await act("USE")
		await frames(rate+2)
		assert(table.seat.sitting)
	else:
		await travel(8)
		var a = c.chapter
		await arrive(a.HUB+a.exchange.ENTRY)
		await act("USE")
		for i in 45*rate:
			if a.clock-a.exchange.arrival>=6.4: break
			await process_frame
		assert(a.direction==a.exchange.RIDING)
		await say("knock_back")
	await say("answer")
	await say("credits")
	if other and not together:
		await aim(p.interior_world.active.seat.global_position+Vector3.UP*.32)
		await act("USE")
		await frames(rate)
	if c.aurelia:
		for i in 36*rate:
			if c.chapter.direction==0: break
			await process_frame
		assert(c.chapter.direction==0)
	await travel(10)
	await meet(3)
	await say("visit")

# Wait for a courier on an already open bridge. After the initial approach
# use the real stick, matching his speed from measured positions.
func accompany(street):
	var partner
	for frame in rate*100:
		for j in [1,3,5]:
			var walker=street.actors[j]
			var x: float = fposmod(walker.position.x,100.)
			if x>=40. and x<=60.:
				partner=walker
				break
		if partner: break
		await process_frame
	assert(partner)
	var gap := 2.05 if partner.position.z<70. else -2.05
	await arrive(partner.global_position+Vector3(0,.95,gap))
	await aim(partner.global_position+Vector3.UP*1.6)
	var start: Vector3=p.position
	finger(ui.stick_pos,true,3)
	for frame in rate*10:
		var delta: Vector3=partner.global_position+Vector3(0,0,gap)-p.position
		var motion: Vector3=p.global_basis.inverse()*delta
		var force := Vector2(motion.x,motion.z).limit_length(.88)
		var drag := InputEventScreenDrag.new()
		drag.index=3
		drag.position=ui.stick_pos+force*pad.stick_radius(ui.size)
		root.push_input(drag,true)
		await process_frame
		if story.cached.event=="walk": break
	finger(ui.stick_pos,false,3)
	print("ESCORT ",start," -> ",p.position," matched=",story.escort.metres)
	assert(story.escort.metres>=6. and story.cached.actor==partner)
	await say("walk")
