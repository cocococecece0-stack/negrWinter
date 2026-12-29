extends SceneTree
## A clean XDG directory is required. No game captures.
const S=preload("res://native/interface/session.gd")
const O=preload("res://native/interface/options.gd")
var game
var hub
var pad
func _initialize(): call_deferred("run")
func frames(n:=3):
	for i in n: await process_frame
func touch(id:int,p:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=p
	e.pressed=down
	root.push_input(e,true)
func drag(id:int,p:Vector2,delta:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=p
	e.relative=delta
	root.push_input(e,true)
func tap(p:Vector2):
	touch(1,p,true)
	touch(1,p,false)
	await frames()
func press(key:String):
	assert(hub.visible and hub.buttons.has(key))
	await frames()
	var btn:Button=hub.buttons[key]
	assert(btn.size.x>88 and btn.size.y>42)
	await tap(btn.get_global_rect().get_center())
func boot():
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await frames(6)
	game=current_scene
	hub=game.ui.hub
	pad=game.ui.touch
	assert(hub.visible and paused and hub.page=="title")

func run():
	assert("wi/data/" in OS.get_environment("XDG_DATA_HOME") or OS.get_cmdline_user_args().has("--disposable"))
	assert(OS.get_cmdline_user_args().has("--interactive"))
	root.disable_3d=true
	await boot()
	await press("world")
	await frames()
	assert(hub.preview and hub.preview.board.count>10000 and not current_scene.has_node("Districts"))
	await tap(hub.regions.CITY3.get_center())
	assert(hub.preview.city==3 and hub.preview.board.count>20)
	await tap(hub.regions.CLOSE.get_center())
	assert(paused and hub.page=="title" and not hub.preview)
	await press("settings")
	await press("picture")
	var scale:=root.scaling_3d_scale
	await press("render")
	assert(root.scaling_3d_scale!=scale)
	await press("undo")
	assert(is_equal_approx(root.scaling_3d_scale,scale))
	await press("back")
	await press("controls")
	await press("invert")
	assert(O.axis().y<0)
	await press("reset")
	assert(O.axis().is_equal_approx(Vector2.ONE))
	await press("back")
	await press("back")
	await press("new")
	await press("confirm")
	await frames(6)
	game=current_scene
	pad=game.ui.touch
	hub=game.ui.hub
	assert(game.ready_to_play and not paused and not hub.visible)
	print("TITLE_PASS new, settings, reset, rollback")
	var old:Vector3=game.hero.position
	touch(0,pad.center+Vector2.UP*86,true)
	await frames(14)
	touch(0,pad.center,false)
	assert(game.hero.position.distance_to(old)>.05)
	pad.press(KEY_M)
	await frames()
	var a=game.ui.atlas
	assert(a.board and a.board.count>5)
	await tap(a.global_position+Vector2(168,148))
	assert(pad.radar.pin.is_finite())
	pad.press(KEY_ESCAPE)
	game.hero.position=game.car.position+Vector3.RIGHT*2.2
	pad.refresh()
	pad.press(KEY_E)
	await frames(80)
	assert(game.car.occupied)
	pad.press(KEY_C)
	assert(game.car.cockpit)
	pad.press(pad.PARK)
	assert(pad.held(KEY_SPACE))
	pad.press(KEY_ESCAPE)
	assert(pad.pad==Vector2.ZERO and pad.hands.is_empty())
	pad.press(KEY_ESCAPE)
	pad.press(KEY_M)
	pad.press(KEY_8)
	await frames(9)
	game=current_scene
	pad=game.get_node("TouchControls")
	var h=pad.overlay
	assert(game.save_slot==S.slot(S.active))
	await tap(pad.ACTIONS.ATLAS*h.size)
	assert(paused and h.atlas)
	var p:Vector2=h.map_start
	var r:float=h.map_range
	touch(10,p,true)
	touch(11,p+Vector2(100,0),true)
	drag(11,p+Vector2(155,28),Vector2(55,28))
	touch(10,p,false)
	touch(11,p+Vector2(155,28),false)
	await frames()
	assert(h.map_range<r and absf(h.atlas.board.yaw)>.05 and not h.chart.pin.is_finite())
	for city in [0,1,2,3]:
		h.choose("CITY"+str(city))
		await frames()
		var b=h.atlas.board
		assert(b.city==city and b.count>20 and b.world_3d!=game.get_world_3d())
		var pos:Vector2=h.map_center
		assert(b.ground(b.screen(pos)).distance_to(pos)<.15)
		print("FULL CITY ",city," instances ",b.count," scale ",h.map_range)
	h.choose("TOP")
	h.choose("DECK")
	await frames()
	assert(h.atlas.board.flat and h.atlas.board.level==0)
	h.choose("HOME")
	await frames()
	await tap(h.map_start+Vector2(0,-25))
	assert(h.chart.pin.is_finite())
	h.choose("STAR")
	h.choose("FIND")
	h.atlas.search.text="Север"
	await frames()
	assert(h.atlas.visible_rows.size()>0)
	h.choose("POI0")
	h.choose("GO")
	h.choose("CLOSE")
	await frames()
	assert(not paused and h.find_children("*","SubViewport",true,false).is_empty())
	print("ATLAS_PASS orbit, pinch, full cities, orthographic, search, pin, disposal")
	h.open("PAUSE")
	await frames()
	h.choose("OPTIONS")
	hub=h.hub
	await press("back")
	assert(paused and not hub.visible)
	h.choose("SAVE")
	assert(game.world.save_world())
	var id:=S.active
	assert(S.inspect(id).world)
	await boot()
	await press("continue")
	await frames(9)
	assert(current_scene.has_node("TouchControls") and current_scene.save_slot==S.slot(id))
	assert(current_scene.get_node("TouchControls").overlay.chart.pin.is_finite())
	print("JOURNEY_PASS main.tscn walk map goal car cockpit brake winter save exit continue")
	quit()
