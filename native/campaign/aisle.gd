extends Node
## The Exchange moves the body to its anchor first. Walk inside the clear
## aisle in coach coordinates, never integrating the world's train velocity.
const Glass = preload("res://native/mobile/skin.gd")
const ROW := 1.62
var d
var hud
var pad
var face := Control.new()
var stick := -1
var button := -1
var down := Vector2.ZERO
var axis := Vector2.ZERO
var offset := Vector2.ZERO
var sit := 0.
var sitting := false
var active := false
var enabled := false
var signalled := false
var request := false

func _ready():
	d=get_parent()
	pad=d.game.get_node("TouchControls")
	hud=pad.overlay
	face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	face.hide()
	hud.add_child(face)
	face.draw.connect(_draw)
	process_physics_priority=55
	process_mode=Node.PROCESS_MODE_ALWAYS

func reset_input():
	stick=-1
	button=-1
	axis=Vector2.ZERO

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		reset_input()

func _process(_dt):
	if active and (get_tree().paused or hud.sheet!="" or d.game.transit.opened):
		reset_input()
		face.hide()

func _toggle():
	if sitting or absf(offset.y-ROW)<.64:
		sitting=not sitting
		d.p.viewmodel.play_action("interact")
	else:
		# The request is reversible. The real station door opens on the
		# next dwell, never over the viaduct.
		request=not request
		d.cues.play("dot")

func _input(event):
	if not enabled or get_tree().paused or hud.sheet!="" or d.game.transit.opened: return
	if event is InputEventKey:
		if event.keycode!=KEY_E: return
		if event.pressed and not event.echo: _toggle()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not pad.enabled: return
		var index: int=event.index
		if event is InputEventScreenDrag:
			if index==stick:
				axis=((event.position-hud.stick_pos)/pad.stick_radius(hud.size)).limit_length()
				if axis.length()<.12: axis=Vector2.ZERO
			elif index==button:
				if down.distance_to(event.position)>20.: button=-1
			else: return
		elif event.pressed and not event.canceled:
			if stick<0 and event.position.distance_to(hud.stick_pos)<pad.stick_radius(hud.size)*1.08:
				stick=index
				axis=((event.position-hud.stick_pos)/pad.stick_radius(hud.size)).limit_length()
			elif button<0 and event.position.distance_to(hud.size*pad.ACTIONS.USE)<hud.diameter("USE")*.5:
				button=index
				down=event.position
			else: return
		elif index==stick:
			axis=Vector2.ZERO
			stick=-1
		elif index==button:
			button=-1
			if not event.canceled and down.distance_to(event.position)<20.: _toggle()
		else: return
	else: return
	get_viewport().set_input_as_handled()

func _draw():
	if not active or not enabled: return
	if pad.enabled: Glass.stick(face,hud.stick_pos,pad.stick_radius(hud.size),axis)
	var en: bool=d.book.language=="en"
	var label: String=("Stand up" if en else "Встать") if sitting else ("Take seat 07" if en else "Сесть · 07")
	if not sitting and absf(offset.y-ROW)>=.64:
		label=("Stop requested" if en else "Выход заказан") if request else ("Request stop" if en else "К выходу")
	var at: Vector2=hud.size*pad.ACTIONS.USE
	Glass.panel(face,Rect2(at-Vector2(92,38),Vector2(184,76)),true)
	Glass.text(face,at+Vector2(-75,6),("E  " if hud.desktop else "")+label,154,18,Glass.GOLD,true)

func _end():
	if not active: return
	active=false
	enabled=false
	request=false
	signalled=false
	sitting=false
	sit=0.
	offset=Vector2.ZERO
	face.hide()
	reset_input()

func _physics_process(dt):
	if get_tree().paused or not is_instance_valid(d.p) or d.game.transit.opened: return
	if not d.city.aurelia or d.game.leaving or d.memory.id() not in ["coach","catalogue","answer","credits","free"]:
		_end()
		return
	var a=d.city.chapter
	var line=a.exchange
	var t: float=a.clock-line.arrival
	if a.direction!=line.RIDING or line.release>=0. or t<5.32 or t>=line.CYCLE:
		_end()
		return
	active=true
	enabled=t<line.CYCLE-2.8
	if not enabled:
		reset_input()
		sitting=false
		if not signalled:
			d.cues.play("dot")
			signalled=true
	var dir: Vector3=d.p.global_basis*Vector3(axis.x+float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,axis.y+float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	if not enabled:
		offset=offset.move_toward(Vector2.ZERO,dt*2.3)
	elif sitting:
		offset=offset.move_toward(Vector2(0,ROW),dt*1.45)
	elif sit<.05:
		offset+=Vector2(dir.x,dir.z).limit_length()*dt*1.72
		# Wider passing bay opposite the doors, narrower between seat backs.
		var half_width:=.43+.8*(1.-smoothstep(.3,1.,absf(offset.y)))
		offset=offset.clamp(Vector2(-half_width,-4.05),Vector2(half_width,4.05))
	sit=move_toward(sit,float(sitting and absf(offset.y-ROW)<.12),dt*2.)
	var at := Vector3(offset.x,0,offset.y).lerp(Vector3(-1.33,-.38,ROW),smoothstep(0.,1.,sit))
	d.p.global_position+=at
	face.visible=enabled
	face.queue_redraw()

func _exit_tree():
	if is_instance_valid(face): face.queue_free()
