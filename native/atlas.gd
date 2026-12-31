extends Control
## Pacific uses the same relief renderer as the four expedition maps.
const Board=preload("interface/relief.gd")
const Presenter=preload("interface/atlas.gd")
const Glass=preload("mobile/skin.gd")
const Radar=preload("mobile/radar.gd")
var game
var guide:=Radar.new()
var board:Board
var focus:=Vector2.ZERO
var radius:=1150.
var fingers:={}
var drag:=false
var start:=Vector2.ZERO
var box:=Rect2(0,0,336,336)

func activate(on:bool):
	fingers.clear()
	if not on:
		if board:
			board.queue_free()
			board=null
		return
	if game.ui.touch: guide=game.ui.touch.radar
	guide.avenue(game)
	if not board:
		board=Board.new()
		add_child(board)
		for pair in game.city.solids:
			if not pair[1].visible: continue
			if pair[1].has_meta("relief"): board.outcrops.append(pair[1].transform)
			else: board.pacific.append(pair[0])
		board.range_mesh=game.city.get_node("SkylineApron").mesh
		board.network=[Rect2(0,0,17,340)]
		board.pitch=76.
	radius=1150.
	focus=Vector2.ZERO
	queue_redraw()

func _input(event):
	if not board or not is_visible_in_tree(): return
	if event is InputEventMouseButton:
		if not box.has_point(event.position-global_position): return
		if event.button_index==MOUSE_BUTTON_LEFT:
			point(-1,event.position-global_position,event.pressed,event.canceled)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			radius=clampf(radius*(.62 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.5),20.,1280.)
		else: return
	elif event is InputEventScreenTouch:
		if not box.has_point(event.position-global_position) and not fingers.has(event.index): return
		point(event.index,event.position-global_position,event.pressed,event.canceled)
	elif event is InputEventScreenDrag and fingers.has(event.index): motion(event.index,event.relative)
	elif event is InputEventMouseMotion and fingers.has(-1): motion(-1,event.relative)
	else: return
	queue_redraw()
	get_viewport().set_input_as_handled()

func point(id:int,p:Vector2,pressed:bool,canceled:bool):
	if pressed and not canceled:
		start=p
		drag=not fingers.is_empty()
		fingers[id]=p
	elif fingers.has(id):
		fingers.erase(id)
		if not canceled and not drag and p.distance_to(start)<12. and board.frame.has_area():
			var q:=board.ground(p)
			if q.abs().x<=1080 and q.abs().y<=1080:
				guide.pin=Vector2.INF if guide.pin.distance_to(q)<radius*.09 else q
				guide.source=Vector2.INF
				guide.avenue(game)

func motion(id:int,delta:Vector2):
	var a:Vector2=fingers[id]
	var b:=a+delta
	if fingers.size()==1:
		focus=(focus+board.ground(a)-board.ground(b)).clamp(Vector2(-1080,-1080),Vector2(1080,1080))
		drag=drag or b.distance_to(start)>12.
	elif fingers.size()==2:
		var other:Vector2=fingers[fingers.keys()[1] if fingers.keys()[0]==id else fingers.keys()[0]]
		board.yaw-=(a-other).angle_to(b-other)
		radius=clampf(radius*maxf(18.,a.distance_to(other))/maxf(18.,b.distance_to(other)),20.,1280.)
	fingers[id]=b

func _draw():
	if not board: return
	board.show_area(4,box,focus,radius,-1,[])
	draw_texture_rect(board.get_texture(),box,false)
	for i in range(1,guide.route.size()):
		var a:=board.screen(guide.route[i-1])
		var b:=board.screen(guide.route[i])
		if a.is_finite() and b.is_finite(): Radar.map_line(self,box,a,b,Presenter.MINT,3.)
	for i in 5:
		var p:=board.screen(Radar.flat(game.points[i]))
		if box.grow(-12).has_point(p):
			draw_circle(p,12,Glass.INK)
			Glass.text(self,p-Vector2(10,0),str(i+1),20,16,Glass.GOLD,true)
	var dest:=board.screen(guide.target) if guide.target.is_finite() else Vector2.INF
	if box.grow(-16).has_point(dest): Glass.icon(self,"pin",dest,26,Glass.GOLD)
	var here:=board.screen(guide.eye)
	if box.grow(-15).has_point(here):
		draw_circle(here,14,Glass.INK)
		Presenter.arrow(self,here,Vector2.UP.rotated(board.yaw+guide.bearing),12.,Presenter.MINT)
	var text:="×  Ещё раз по метке, чтобы убрать" if guide.pin.is_finite() else "Жест или колесо  ·  %d м"%roundi(radius*2)
	if guide.pin.is_finite() and guide.route.is_empty(): text="Нет доступного пути"
	Glass.text(self,Vector2(0,359),text,336,16)
