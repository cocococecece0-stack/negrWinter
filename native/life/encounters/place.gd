extends Node3D
## One streamed set, no per-object process functions. All poses in local metres.
const Kit = preload("res://native/architecture_mesh.gd")
const Sound = preload("res://native/interior_world/sound.gd")
const GOLD := Color("cb9753")
const INK := Color("2d3943")
const OAK := Color("714331")
const PAPER := Color("e8d4a8")
const HOT := Color("ffb34c")
const BLUE := Color("76ced3")
const RED := Color("a73432")
var life
var notes
var id: String
var title: String
var answers: Array
var targets := {}
var now := 0.
var step := 0
var seen := 0
var age := 0.
var outcome := ""
var point := ""
var eye := Vector3.ZERO
var feet := Vector3.ZERO
var voice := AudioStreamPlayer3D.new()
var light := OmniLight3D.new()
var last_sound := -1
var leases := {}
var watch := ""
var since := 0.
var replay := -100.

func install(owner, book, row: Array):
	life = owner
	notes = book
	id = row[0]
	name = "Encounter"+id
	title = row[2]
	global_position = row[1]
	voice.max_distance = 7.
	voice.volume_db = -7.
	add_child(voice)
	light.omni_range = 2.45
	light.light_color = HOT
	light.light_energy = 0.
	light.shadow_enabled = false
	add_child(light)
	build()
	sync()

func build(): pass
func display(): pass
func hint(_part: String) -> String: return ""
func use(_part: String): pass
func undone(_old: int): say("Предмет снова на месте")
func witness(_old: int) -> int: return 0

func sync():
	now = life.climate.clock.seconds
	eye = to_local(life.player.ray.global_position)
	feet = to_local(life.player.global_position)
	var record: Dictionary = notes.read(id)
	step = int(record.step)
	age = maxf(0.,now-float(record.at))
	seen = notes.evidence(id)
	outcome = notes.result(id)
	if not outcome in answers: outcome = ""
	display()

func release():
	for actor in leases: life.citizens.release(actor,StringName(name))
	voice.stop()

func gesture(actor: String, action: StringName, duration: float):
	if life.citizens.request(actor,StringName(name),action,duration):
		leases[actor] = true

func target(key: String, at: Vector3, radius := .19, reach := 2.9):
	targets[key] = [at,radius,reach]

func focus() -> String:
	var ray = life.player.ray
	var direction: Vector3 = -ray.global_basis.z
	var limit := 6.
	if ray.is_colliding(): limit = ray.global_position.distance_to(ray.get_collision_point())+.075
	var best := 1.
	var hit := ""
	for key in targets:
		var t: Array = targets[key]
		var d: Vector3 = t[0]-eye
		var along := d.dot(direction)
		if along<.12 or along>minf(limit,t[2]): continue
		var miss: float = (d-direction*along).length_squared()/(t[1]*t[1])
		if miss<best:
			hit = key
			best = miss
	return hit

func observe(key: String, seconds: float) -> bool:
	if watch!=key or now<since:
		watch = key
		since = now
	return now-since>=seconds

func say(text: String, duration := 3.8):
	life.notify(text,duration)

func chime(at: Vector3, hz: float, caption: String, beat: int):
	if beat==last_sound or eye.distance_squared_to(at)>36. or life.scene.transit.opened: return
	last_sound = beat
	if life.message.is_empty(): say(caption,1.35)
	if DisplayServer.get_name()!="headless":
		voice.position = at
		voice.stream = Sound.voice(hz,.32,.86)
		voice.play()

func move(next: int, response: String, bits := 0):
	if notes.change(id,next,bits):
		say(response)
		sync()
	else: say("Запись не удалась. Повторите действие.")

func rewind():
	var previous := step
	if notes.change(id,-1,witness(previous),true):
		replay = now
		sync()
		undone(previous)
	else: say("Сейчас возврат невозможен")

func decide(index: int, response: String):
	if notes.journal.commit_decision(notes.DECISION+id,answers[index]):
		sync()
		say(response,5.)
		life.citizens.encounter.emit(notes.DECISION+id,StringName(outcome))
	else: say("Решение не записано")

func mesh(kit, label: String, at := Vector3.ZERO) -> MeshInstance3D:
	var model := Kit.place(self,kit.bake(),label,22.)
	model.position = at
	return model

func lamp(at: Vector3, radius := .06, tint := HOT) -> MeshInstance3D:
	var m := Kit.new()
	m.taper(Vector3.DOWN*radius,radius*2.,radius,radius*.83,tint,Kit.LIGHT,12)
	return mesh(m,"Glass",at)

func slip(at: Vector3, tint := PAPER) -> MeshInstance3D:
	var m := Kit.new()
	m.box(Vector3(0,.004,0),Vector3(.245,.008,.156),tint,Kit.PAINT)
	for x in [-1.,1.]:
		m.beam(Vector3(x*.119,.01,-.074),Vector3(0,.01,.022),.004,.004,OAK)
	m.taper(Vector3(0,.011,.022),.006,.024,.022,RED,Kit.PAINT,12)
	return mesh(m,"Letter",at)

func wheel(m, p: Vector3, r: float, color: Color, width := .012):
	for j in 24:
		var a := TAU*j/24.
		var b := TAU*(j+1)/24.
		m.beam(p+Vector3(cos(a),0,sin(a))*r,p+Vector3(cos(b),0,sin(b))*r,width,width,color)
