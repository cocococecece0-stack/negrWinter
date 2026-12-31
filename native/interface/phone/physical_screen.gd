extends Node
## Single live portrait texture. The existing Handset is reparented, not
## mirrored or duplicated. Input is projected through the actual screen mesh.
const MODEL:="res://native/interface/phone/physical_handset.gd"
const DISPLAY_SIZE:=Vector2i(416,884)
const MOUSE_FINGER:=1000000
var hub
var handset
var model
var display:SubViewport
var canvas:Control
var pointers:={}
var mouse_down:=false
var last_focus:=false
var refresh_in:=0.
var shown:=false
var last_size:=Vector2.ZERO

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)

static func available(h)->bool:
	return (DisplayServer.get_name()!="headless" or OS.get_cmdline_user_args().has("--physical-phone-qa")) and ResourceLoader.exists(MODEL) and is_instance_valid(h.get_viewport().get_camera_3d())

func open(h,surface)->bool:
	if not available(h): return false
	var camera:Camera3D=h.get_viewport().get_camera_3d()
	if not is_instance_valid(model):
		var script:Script=load(MODEL)
		if not script or not script.can_instantiate(): return false
		model=script.new()
		if not model is Node3D: return false
		camera.add_child(model)
	elif model.get_parent()!=camera: model.reparent(camera,false)
	if not model.has_method("screen_uv") or not model.has_method("get_screen_mesh"):
		model.queue_free()
		model=null
		return false
	if not is_instance_valid(display):
		display=SubViewport.new()
		display.name="PhoneTexture"
		display.size=DISPLAY_SIZE
		display.disable_3d=true
		display.transparent_bg=false
		display.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(display)
		canvas=Control.new()
		display.add_child(canvas)
		canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub=h
	handset=surface
	pointers.clear()
	mouse_down=false
	handset.physical=true
	handset.reparent(canvas,false)
	handset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	handset.rebuild()
	model.set_screen_texture(display.get_texture())
	last_size=h.get_viewport().get_visible_rect().size
	if model.has_method("set_view_aspect"): model.set_view_aspect(last_size.x/maxf(1.,last_size.y))
	last_focus=handset.active!="phone"
	if model.has_method("set_focus_mode"): model.set_focus_mode(last_focus,true)
	model.set_presented(true)
	shown=true
	refresh_in=1.
	request_frame()
	set_process(true)
	return true

func request_frame():
	if is_instance_valid(display) and shown: display.render_target_update_mode=SubViewport.UPDATE_ONCE

func clear_input():
	pointers.clear()
	mouse_down=false
	if is_instance_valid(handset): handset.suspend()

func detach(immediate:=false):
	# Keep the one texture and model for the close animation/reopen. No
	# second viewport, no input capture, no per-frame render when stowed.
	shown=false
	set_process(false)
	clear_input()
	if is_instance_valid(model): model.set_presented(false,immediate)
	if is_instance_valid(display): display.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if is_instance_valid(handset):
		handset.physical=false
		if is_instance_valid(hub) and handset.get_parent()!=hub:
			handset.reparent(hub,false)
			handset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	handset=null

func _exit_tree():
	if is_instance_valid(model): model.queue_free()

func _process(delta:float):
	if not shown or not is_instance_valid(handset) or not is_instance_valid(hub): return
	var camera:Camera3D=hub.get_viewport().get_camera_3d()
	if not is_instance_valid(camera) or not is_instance_valid(model):
		hub.call_deferred("phone_fallback",false)
		set_process(false)
		return
	if model.get_parent()!=camera: model.reparent(camera,false)
	var dimensions:Vector2=hub.get_viewport().get_visible_rect().size
	if dimensions!=last_size:
		last_size=dimensions
		if model.has_method("set_view_aspect"): model.set_view_aspect(last_size.x/maxf(1.,last_size.y))
	var focus:bool=handset.active!="phone"
	if focus!=last_focus:
		last_focus=focus
		if model.has_method("set_focus_mode"): model.set_focus_mode(focus)
		request_frame()
	refresh_in-=delta
	if refresh_in<=0. and pointers.is_empty() and handset.fingers.is_empty() and handset.scroll_pointer<0:
		refresh_in=1.
		if handset.refresh_physical(): request_frame()

func point(at:Vector2)->Vector2:
	if not shown or not is_instance_valid(model) or not is_instance_valid(hub): return Vector2.INF
	var camera:Camera3D=hub.get_viewport().get_camera_3d()
	if not is_instance_valid(camera): return Vector2.INF
	var uv:Vector2=model.screen_uv(camera,at)
	if uv.x<0. or uv.y<0. or uv.x>1. or uv.y>1. or not uv.is_finite(): return Vector2.INF
	return uv*Vector2(DISPLAY_SIZE)

func _touch(index:int,at:Vector2,pressed:bool,canceled:=false):
	if not is_instance_valid(handset): return
	var p:=point(at)
	if pressed:
		if not p.is_finite() or pointers.has(index): return
		pointers[index]=p
	else:
		if not pointers.has(index): return
		if not p.is_finite():
			p=pointers[index]
			canceled=true
		pointers.erase(index)
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.position=p
	event.pressed=pressed
	event.canceled=canceled
	handset.handle(event)
	request_frame()

func _drag(index:int,at:Vector2):
	if not pointers.has(index) or not is_instance_valid(handset): return
	var p:=point(at)
	if not p.is_finite():
		_touch(index,at,false,true)
		return
	var event:=InputEventScreenDrag.new()
	event.index=index
	event.position=p
	event.relative=p-pointers[index]
	pointers[index]=p
	handset.handle(event)
	request_frame()

func handle(event:InputEvent)->bool:
	if not shown or not is_instance_valid(handset): return false
	if event is InputEventScreenTouch:
		_touch(event.index,event.position,event.pressed,event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index,event.position)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			mouse_down=event.pressed
			_touch(MOUSE_FINGER,event.position,event.pressed)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var p:=point(event.position)
			if p.is_finite() and is_instance_valid(handset.scroll_body) and handset.scroll_body.get_global_rect().has_point(p):
				handset.scroll_body.get_v_scroll_bar().value+=(-90. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 90.)
				request_frame()
	elif event is InputEventMouseMotion and mouse_down:
		_drag(MOUSE_FINGER,event.position)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_N:
		hub.close()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not handset.handle(event) and is_instance_valid(display):
			display.push_input(event,true)
			request_frame()
	# Consume all player-facing input while handset owns interaction. The
	# world is not globally paused; never dispatch these touches to gameplay.
	return true
