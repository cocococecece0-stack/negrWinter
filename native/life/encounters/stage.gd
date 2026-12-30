extends "res://native/life/encounters/place.gd"
## Shared set tools. Coordinates are relative to the pavement under the set.
const Resident = preload("res://native/aurelia_walker.gd")
var barrier: StaticBody3D
var actor_count := 0
var trace: Node3D
var key_frame := -1
var held_key := 0
var greeted := false
var committed_at := -INF

# Only the immediate audience sees the final movement. A new lease, disk
# restore or rollback across this instant reconstructs the settled arrangement.
func decide(index: int, response: String):
	committed_at = now
	super.decide(index,response)
	if outcome=="": committed_at = -INF

func settle(duration: float) -> float:
	if outcome=="": return 0.
	if now<committed_at: committed_at = -INF
	return smoothstep(0.,duration,now-committed_at)

# Reserve only if the normal player dispatcher actually reaches this set.
# Unhandled key presses consumed by a door, map or transport never get a ticket.
func _input(event: InputEvent):
	if not event is InputEventKey or event.echo or not event.keycode in [KEY_E,KEY_R]: return
	if event.pressed:
		key_frame = Engine.get_process_frames()
		held_key = event.keycode
	else:
		key_frame = -1
		life.encounters.release(-2 if event.keycode==KEY_E else -3,event.is_canceled())

func key_source(reverse: bool) -> int:
	if key_frame!=Engine.get_process_frames() or held_key!=(KEY_R if reverse else KEY_E): return -1
	key_frame = -1
	return -3 if reverse else -2

func _notification(what: int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and life:
		key_frame = -1
		life.encounters.cancel()

func greet(at: Vector3, caption: String, tone: float):
	if greeted or outcome=="" or feet.distance_squared_to(at)>8. or life.scene.transit.opened: return
	greeted = true
	chime(at,tone,caption,-2)


func block(at: Vector3, size: Vector3):
	if not barrier:
		barrier = StaticBody3D.new()
		barrier.name = "Boundary"
		add_child(barrier)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	barrier.add_child(shape)
	shape.position = at

func actor(at: Vector3, color: Color, role := "Dock", look := -1):
	var a := Resident.new()
	add_child(a)
	a.position = at
	a.setup(color,look if look>=0 else int(id)*2+actor_count,role)
	actor_count += 1
	return a

func perform(a, at: Vector3, toward: Vector3, action: StringName, distance := 0., speed := 0.):
	a.visible = feet.distance_squared_to(at)<125.
	if not a.visible: return
	a.position = at
	var d := toward-at
	a.rotation.y = atan2(-d.x,-d.z)
	a.life_action = action
	a.pose(distance,speed)

func watched(key: String, valid: bool, seconds := .65) -> bool:
	if valid and focus()==key:
		return observe(key,seconds)
	watch = ""
	return false

func cycle(period: float, shift := 0.) -> float:
	return fposmod(now+shift,period)/period

func glow(at: Vector3, energy: float, tint := HOT):
	light.position = at
	light.light_color = tint
	light.light_energy = energy if eye.distance_squared_to(at)<64. else 0.

func plaque(m, text: String, at: Vector3, w: float, h: float, tint := PAPER):
	m.pose = Transform3D(Basis(Vector3.UP,PI),at)
	m.lettering(text,Vector3.ZERO,w,h,tint)
	m.pose = Transform3D.IDENTITY

func signboard(m, at: Vector3, title_text: String, w := .85):
	m.box(at,Vector3(w,.24,.045),INK,Kit.PAINT)
	plaque(m,title_text,at+Vector3.FORWARD*.025,w*.88,.13)

func bench(m, at: Vector3, length: float):
	for z in [-.15,0.,.15]:
		m.box(at+Vector3(0,.45,z),Vector3(length,.05,.14),OAK,Kit.ASH)
	for x in [-.4,.4]:
		m.box(at+Vector3(x*length,.215,0),Vector3(.066,.43,.396),INK,Kit.METAL)

func aftermath(model: Node3D, at: Vector3):
	# Inspectable physical evidence. Always derived from the persisted answer.
	trace = model
	model.visible = outcome!=""
	model.position = at
