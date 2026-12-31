extends Control
## A single modal owner. Real Buttons/HSliders keep native PC and pad focus.
const T=preload("graphite.gd")
const Glass=preload("../../mobile/skin.gd")
const O=preload("../options.gd")
var h
var area:=Rect2()
var items:={}
var rails:={}
var fingers:={}
var rows:=[]
var active:=""
var stack:=[]
var message:Label
var reserved:=false

func mount(hub,initial:String):
	h=hub
	h.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	active=initial
	rebuild()
	resized.connect(rebuild)

func clear():
	fingers.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	items.clear()
	rails.clear()
	rows.clear()
	h.buttons.clear()

func rebuild():
	if not is_inside_tree() or not h or size.x<1.: return
	var focus:=""
	for id in items:
		if items[id].has_focus(): focus=id
	clear()
	theme=T.make(O.values.contrast,O.values.text_scale)
	area=Glass.bounds(size).grow(-12)
	var side:=maxf(0.,(area.size.x-1480.)*.5)
	area=area.grow_individual(-side,0,-side,0)
	build()
	for key in items:
		if items[key].disabled: continue
		if focus!="" and items.has(focus) and not items[focus].disabled: key=focus
		items[key].grab_focus()
		break
	queue_redraw()

func build(): pass
func choose(_key:String): pass
func slide(_key:String,_value:float): pass
func close():
	if h.root_page==h.page: h.close()
	else: h.go(h.root_page)

func back():
	if stack.is_empty(): close()
	else:
		active=stack.pop_back()
		rebuild()

func push(route:String):
	stack.append(active)
	active=route
	rebuild()

func rectangle(rect:Rect2,bg:Color,radius:=14):
	var pane:=Panel.new()
	pane.mouse_filter=MOUSE_FILTER_IGNORE
	pane.add_theme_stylebox_override("panel",T.box(bg,T.EDGE,radius))
	add_child(pane)
	pane.position=rect.position
	pane.size=rect.size

func text(value:String,r:Rect2,px:=20,color:=T.PAPER,wrap:=false) -> Label:
	var node:=T.label(self,value,px,color)
	node.position=r.position
	node.size=r.size
	if wrap:
		node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		node.clip_text=true
		node.max_lines_visible=maxi(1,floori(r.size.y/(px*1.3)))
	return node

func btn(id:String,value:String,r:Rect2,chosen:=false,enabled:=true) -> Button:
	var b:=T.action(self,value,activate.bind(id),chosen)
	b.disabled=not enabled
	b.name="Action"+str(items.size())
	b.position=r.position
	b.size=r.size
	b.tooltip_text=value
	b.accessibility_name=value
	b.add_theme_font_size_override("font_size",clampi(floori((r.size.x-21.)/maxi(1,value.get_slice("\n",0).length())*1.56),15,19+2*O.values.text_scale))
	b.add_theme_color_override("font_pressed_color",T.GOLD)
	items[id]=b
	h.buttons[id]=b
	return b

func mark(button:Button,icon_id:String,width:=26):
	var glyph:=preload("../symbols.gd").get_icon(icon_id)
	if glyph:
		button.icon=glyph
		button.expand_icon=true
		button.add_theme_constant_override("icon_max_width",width)
		button.add_theme_constant_override("h_separation",12)
		button.add_theme_color_override("icon_pressed_color",T.GOLD)

func activate(id:String):
	if not is_visible_in_tree() or not items.has(id) or items[id].disabled: return
	O.feedback()
	choose(id)

func slider(id:String,label:String,value:float,low:float,high:float,r:Rect2):
	var label_width:=clampf(r.size.x*.39,150.,225.)
	text(label,Rect2(r.position,Vector2(label_width,r.size.y)),18,T.PAPER)
	var tip:=text("%d %%"%value,Rect2(r.end.x-68,r.position.y,68,r.size.y),18,T.GOLD)
	tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var node:=HSlider.new()
	node.min_value=low
	node.max_value=high
	node.step=1.
	node.value=value
	node.accessibility_name=label
	node.scrollable=false
	node.focus_mode=FOCUS_ALL
	add_child(node)
	node.position=r.position+Vector2(label_width+7,0)
	node.size=Vector2(r.size.x-label_width-84,r.size.y)
	node.value_changed.connect(func(n):
		tip.text="%d %%"%roundi(n)
		slide(id,n))
	rails[id]=node

func slide_at(id:String,pos:Vector2):
	var bar:HSlider=rails[id]
	var f:=clampf((pos.x-bar.global_position.x-7.)/maxf(1.,bar.size.x-14.),0.,1.)
	bar.value=lerpf(bar.min_value,bar.max_value,f)

func handle(e:InputEvent) -> bool:
	if e.is_action_pressed("ui_cancel") or (e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE):
		back()
		return true
	if e is InputEventScreenTouch:
		var idx:int=e.index
		if e.pressed and not e.canceled:
			if fingers.has(idx): return true
			for key in rails:
				if rails[key].get_global_rect().has_point(e.position):
					if not fingers.values().any(func(c):return c.key==key):
						fingers[idx]={"key":key,"at":e.position,"slider":true,"initial":rails[key].value}
						rails[key].grab_focus()
						slide_at(key,e.position)
					return true
			for key in items:
				if items[key].disabled or not items[key].get_global_rect().has_point(e.position): continue
				fingers[idx]={"key":key,"at":e.position,"slider":false}
				items[key].grab_focus()
				break
		elif fingers.has(idx):
			var capture:Dictionary=fingers[idx]
			fingers.erase(idx)
			if capture.slider:
				if e.canceled: rails[capture.key].value=capture.initial
				else: slide_at(capture.key,e.position)
			elif not e.canceled and capture.at.distance_to(e.position)<19. and items[capture.key].get_global_rect().has_point(e.position):
				activate(capture.key)
		return true
	if e is InputEventScreenDrag:
		if fingers.has(e.index):
			var capture:Dictionary=fingers[e.index]
			if capture.slider: slide_at(capture.key,e.position)
			elif capture.at.distance_to(e.position)>19.: fingers.erase(e.index)
		return true
	return false

func suspend():
	fingers.clear()

func dispose():
	fingers.clear()
	h.buttons.clear()
	h.remove_child(self)
	queue_free()
