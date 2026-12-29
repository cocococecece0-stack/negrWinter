extends Node3D
## The player and the world are the only persistent owners. One resident room at most.
const Layout = preload("res://native/interior_world/layout.gd")
const Fixture = preload("res://native/interior_world/fixture.gd")
const Sound = preload("res://native/interior_world/sound.gd")
var player
var demo
var active: Fixture
var audio: Sound
var zone := ""
var inside := false
var hint: Label
var snow_hidden := false
var last_eye := Vector3.INF
var rescan := 0.

func setup(actor):
	name = "InteriorWorld"
	player = actor
	demo = actor.get_parent()

func _transition(data: Dictionary):
	var next: String = data.get("key","")
	inside = data.get("inside",false)
	_shelter(inside and data.get("city",-1)==0)
	if next==zone: return
	if active:
		if hint: hint.hide()
		active.free()
		active = null
	zone = next
	if zone.is_empty(): return
	active = Fixture.new()
	add_child(active)
	var p: Vector3 = data.pose.origin
	active.build(data,player.world,p.distance_to(last_eye)>10.)
	audio = Sound.new()
	active.add_child(audio)
	audio.setup(active)

func _shelter(covered: bool):
	if covered==snow_hidden: return
	var snow = demo.get_node_or_null("Snowfall")
	if not snow or not snow.particles: return
	if covered and not snow.particles.visible: return
	snow.particles.visible = not covered
	snow_hidden = covered

func _physics_process(dt: float):
	var eye: Vector3 = player.global_position
	rescan -= dt
	if eye.distance_squared_to(last_eye)>.0225 or rescan<=0.:
		last_eye = eye
		rescan = .1 if active or absf(eye.x)<20. else .25
		_transition(Layout.locate(demo,eye))
	if not active: return
	var d := active.global_position.distance_squared_to(eye)
	if active.far and d<81.: active.set_distance(false)
	elif not active.far and d>121.: active.set_distance(true)
	active.animate(dt,active.area!=0 or demo.interiors.powered,d<7.84)
	audio.move(player,inside and not active.counter)
	var i := -1
	if inside and d<14. and player.is_physics_processing():
		i = active.aim(player)
	if i<0:
		if hint: hint.hide()
		return
	if not hint:
		var hud = demo.get_node_or_null("MissionHUD")
		if not hud: return
		hint = Label.new()
		hint.name = "InteriorHint"
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_constant_override("outline_size",6)
		hint.add_theme_color_override("font_outline_color",Color("13141c"))
		hud.add_child(hint)
		hint.set_anchors_preset(Control.PRESET_CENTER)
		hint.offset_left = -205.
		hint.offset_right = 205.
		hint.offset_top = 52.
		hint.offset_bottom = 112.
	var controls := "Действие" if Fixture.Visual.mobile() else "E"
	hint.text = controls+"  ·  "+active.prompt(i)
	hint.show()

func try_use(rewind: bool) -> bool:
	if not active or not inside: return false
	var i := active.aim(player)
	if i<0: return false
	if i==4:
		if not rewind or active.seat.sitting: active.seat.toggle(player)
		return true
	if active.activate(i,rewind):
		player.viewmodel.play_action("rewind" if rewind else "interact")
	# Never pass a targeted rewind without history on to a different quest/object.
	return true
