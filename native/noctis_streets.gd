extends Node3D
const Finishes = preload("res://assets/noctis/finish.gd")
## Three southern terraces. Public crossings require both adjacent workshops.
const Market = preload("res://native/noctis_market.gd")
const Walker = preload("res://native/aurelia_walker.gd")
const KEY := "noctis_streets"
const ROOMS := ["Фонарная","Часовая","Печатный двор"]
const JOBS := ["Зажечь фонари","Завести часы","Запустить пресс"]
const STAFF := ["Фонарщица","Часовщик","Печатница"]
const HINTS := ["Свет держит западный конец моста. Теперь нужны часы.",
	"Мои часы соединяют оба берега. Проверь фонари и пресс.",
	"Заказ готов. Когда часы пойдут, откроется дорога на запад."]
const COLORS := [Color("ffa958"),Color("54dacf"),Color("ee86ae")]
const STONE := Color("514d64")
const INK := Color("28263a")
const GOLD := Color("c79255")
const POST := Vector3(0,0,88)
var night
var city
const ORDER := "noctis_imprint"
const TASKS := ["Забрать оттиск","Поставить время","Передать оттиск"]
const DIRECTIONS := ["Печатный двор · Забери оттиск","Часовая · Поставь время","Фонарная · Доставь оттиск","Оттиск доставлен · Огни зажжены"]
var delivery := 0
var lanterns := Node3D.new()
var bits := 0
var failed := -1
var bridges: Array[StaticBody3D] = []
var barriers: Array[StaticBody3D] = []
var signs: Array[Label3D] = []
var indicators: Array[StandardMaterial3D] = []
var workshops: Array[Market] = []
var machines: Array[Node3D] = []
var actors: Array[MultiMeshInstance3D] = []
var steps := [0.,0.,0.,0.,0.,0.]
var goals := [1,1,1,1,1,1]
var pauses := [0.,0.,1.,1.,2.,2.]
var destinations := [0,1,2]
var speech := ""
var speaker := -1
var remaining := 0.
var clock := 0.
var shape := SphereMesh.new()
var cloth := StandardMaterial3D.new()

func setup(owner_city):
	night = owner_city
	city = night.city
	shape.radial_segments = 10
	shape.rings = 5
	cloth.vertex_color_use_as_albedo = true
	var value = city.scene.world.progress.get(KEY,0)
	if value is int or value is float:
		if value>=0 and value<=7 and int(value)==value:
			bits = int(value) & ((1<<mini(night.progress+1,3))-1)
	var stage = city.scene.world.progress.get(ORDER,0)
	if bits==7 and (stage is int or stage is float):
		if stage>=0 and stage<=3 and int(stage)==stage: delivery = int(stage)
	add_child(lanterns)
	Market.procession(lanterns)
	for i in 3:
		_terrace(i)
		if i<2: _crossing(i)
	refresh()

func _body(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	return body

func _label(at: Vector3, caption: String) -> Label3D:
	var label := Label3D.new()
	add_child(label)
	label.position = at
	label.text = caption
	label.font_size = 44
	label.pixel_size = .006
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 46.
	return label

func _terrace(i: int):
	var base := Vector3(i*100.,0,0)
	var body := _body(base)
	var a := []
	var glow := []
	night._block(body,a,Vector3(9,-.55,53),Vector3(6,.9,14),INK)
	night._block(body,a,Vector3(0,-1.1,80),Vector3(56,2,40),STONE)
	for side in [-1,1]:
		night._block(body,a,Vector3(9.+side*2.9,.55,53),Vector3(.2,1.3,14),GOLD)
		night._block(body,a,Vector3(side*27.8,.66,86.5),Vector3(.4,1.52,27),INK)
		night._block(body,a,Vector3(side*27.8,.66,63.5),Vector3(.4,1.52,7),INK)
		if (side<0 and i==0) or (side>0 and i==2):
			night._block(body,a,Vector3(side*27.8,.66,70),Vector3(.4,1.52,6),INK)
		night._block(body,a,Vector3(side*11.7,4,89),Vector3(.6,8.2,18),INK)
		night._block(body,a,Vector3(side*7.5,4,80),Vector3(9,8.2,.6),STONE)
		# Open-front stalls face the public lane.
		for j in 3:
			var pos := Vector3(side*19.,0,78.+j*8.)
			city._solid(body,pos+Vector3.UP*.45,Vector3(4,1.1,5.8))
		for j in 5:
			var post := Vector3(side*(6+j*4),2,65)
			city._solid(body,post,Vector3(.22,4.2,.22))
			glow.append([post+Vector3.UP*1.18,Vector3(.213,.061,.213),Color.WHITE])
	night._block(body,a,Vector3(-11,.65,60.2),Vector3(34,1.5,.4),INK)
	night._block(body,a,Vector3(20,.65,60.2),Vector3(16,1.5,.4),INK)
	night._block(body,a,Vector3(0,.65,99.8),Vector3(56,1.5,.4),INK)
	night._block(body,a,Vector3(0,4,98),Vector3(24,8.2,.5),INK)
	night._block(body,a,Vector3(0,8,89),Vector3(25,.5,20),INK)
	city._solid(body,Vector3(0,.48,90),Vector3(3,1.15,1.2))
	_workshop_collisions(body)
	Market.square(body,i)
	preload("res://native/vegetation/sedge.gd").court(body,i)
	for x in [-4,0,4]:
		for z in [84,89,94]:
			glow.append([Vector3(x,6.07,z),Vector3(.18,.066,.18),Color.WHITE])
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	indicators.append(mat)
	city._batch(body,glow,mat)
	preload("res://native/noctis_architecture.gd").workshop(body,i)
	Market.distant(body,i)
	_machine(i,body,a)
	var workshop := Market.new()
	workshop.bind(body,machines[i])
	workshops.append(workshop)
	Finishes.batch(city,body,a,true)
	_label(base+Vector3(9,2.9,45),"↓ "+ROOMS[i])
	_label(base+Vector3(0,3.,79.6),ROOMS[i])
	_label(base+Vector3(9,2.9,59),"К площади")
	for job in 2:
		var actor := Walker.new()
		add_child(actor)
		actor.setup(shape,cloth,COLORS[i] if job==0 else Color("9a94be"),i*2+job)
		actor.position = base+Vector3(-2,-.09,84) if job==0 else base+Vector3(-15,-.09,69+i)
		actors.append(actor)

# LanternHall projects beyond the original boxes at z=79.7 and x=±12.
# Preserve their interior faces, the centre aisle and all machine triggers.
func _workshop_collisions(body: StaticBody3D):
	for side in [-1.,1.]:
		# Front glazing, door jamb, and three stepped stone buttresses.
		city._solid(body,Vector3(side*7.5,4,79.46),Vector3(9.,8.2,.52))
		city._solid(body,Vector3(side*3.13,4,79.28),Vector3(.9,8.2,.9))
		for bay in 3:
			city._solid(body,Vector3(side*(5.84+3.*bay),4,79.25),Vector3(.91,8.2,.9))
		# Side lancets and the projecting caps between them.
		city._solid(body,Vector3(side*12.13,4,89),Vector3(.28,8.2,18.))
		for bay in [-1,0,1]:
			city._solid(body,Vector3(side*12.56,4,89.+4.42*bay),Vector3(.68,8.2,.91))
	city._solid(body,Vector3(0,4,98.39),Vector3(24.,8.2,.3))
	for bay in [-1.5,-.5,.5,1.5]:
		city._solid(body,Vector3(4.42*bay,4,98.84),Vector3(.91,8.2,.66))

func _machine(i: int, body, a: Array):
	var pivot := Node3D.new()
	body.add_child(pivot)
	machines.append(pivot)
	pivot.position = Vector3(0,4,94)
	for side in [-1,1]:
		var p := Vector3(side*7,1.1,90)
		city._solid(body,p,Vector3(3,2.4,11))
	Market.interior(body,i,pivot)
	night._block(body,a,Vector3(0,.7,94),Vector3(5,1.6,5),STONE)
	# Geometry is built by Market on the same three animated pivots.
	if i==2:
		for side in [-1,1]:
			a.append([pivot.position+Vector3(side*2,0,0),Vector3(.34,6,.4),GOLD,3])

func _crossing(i: int):
	var at := Vector3(50.+100*i,0,70)
	var deck := _body(at)
	bridges.append(deck)
	var a := []
	night._block(deck,a,Vector3.DOWN*.55,Vector3(44,.9,6),INK)
	for side in [-1,1]:
		night._block(deck,a,Vector3(0,.65,side*2.91),Vector3(44,1.5,.18),GOLD)
		var gate := _body(at+Vector3(side*22.3,0,0))
		barriers.append(gate)
		var bars := []
		night._block(gate,bars,Vector3.UP*1.15,Vector3(.35,2.5,6),STONE)
		Finishes.batch(city,gate,bars)
		signs.append(_label(gate.position+Vector3.UP*3.2,""))
	Finishes.batch(city,deck,a)
	preload("res://native/noctis_precinct.gd").deck(deck,44.,3.11,Vector3.ZERO,true)

func refresh():
	lanterns.visible = delivery==3
	Finishes.material().set_shader_parameter("guilds",bits)
	preload("res://native/streetside/guild.gd").relight(bits)
	for family in ["cargo","atelier"]:
		Finishes.stock(family).set_shader_parameter("guilds",bits)
	for i in 3:
		var color: Color = COLORS[i]
		indicators[i].emission = color*(.92 if bits & (1<<i) else .12)
		indicators[i].albedo_color = color
	for i in 2:
		var pair := 3<<i
		var opened: bool = (bits & pair)==pair and night.progress>i
		bridges[i].visible = opened
		bridges[i].collision_layer = 1 if opened else 0
		for end in 2:
			var j := 2*i+end
			barriers[j].visible = not opened
			barriers[j].collision_layer = 0 if opened else 1
			signs[j].text = ROOMS[i+1-end] if opened else "Закрыто · "+ROOMS[i]+" + "+ROOMS[i+1]

func _counter(p: Vector3) -> int:
	for i in 3:
		var d := p-POST-Vector3.RIGHT*100.*i
		if d.y>=0 and d.y<2.6 and d.x*d.x+d.z*d.z<4.: return i
	return -1

func _resident(p: Vector3) -> int:
	var best := -1
	var distance := 5.
	for j in actors.size():
		var d := p.distance_squared_to(actors[j].position+Vector3.UP)
		if d<distance and actors[j].visible:
			distance = d
			best = j
	return best

func _save(key: String, value: int, index: int) -> bool:
	var world = city.scene.world
	var existed: bool = world.progress.has(key)
	var before = world.progress.get(key)
	world.progress[key] = value
	if world.save_world(): return true
	if existed: world.progress[key] = before
	else: world.progress.erase(key)
	failed = index
	return false

func use(player) -> bool:
	var p := to_local(player.global_position)
	if p.z<45. or p.y>3.: return false
	var i := _counter(p)
	if i>=0:
		if bits==7:
			if delivery==3 or i!=2-delivery: return true
			if not _save(ORDER,delivery+1,i): return true
			delivery += 1
		else:
			if bits & (1<<i): return true
			var next := bits | (1<<i)
			if not _save(KEY,next,i): return true
			bits = next
		remaining = 0.
		failed = -1
		refresh()
		night.spill.rebuild()
		return true
	var j := _resident(p)
	if j<0: return false
	speaker = j
	remaining = 5.
	var home := j>>1
	if bits==7:
		speech = DIRECTIONS[delivery]
	elif j%2:
		speech = "Вход в цех напротив фонарей. К площади ведёт узкий мост."
	else:
		speech = HINTS[home] if bits & (1<<home) else "Нужна помощь у пульта. "+JOBS[home]+"."
	return true

func status(player, key: String) -> String:
	var p := to_local(player.global_position)
	if p.z<45. or p.y>3.: return ""
	var i := _counter(p)
	if i>=0:
		if failed==i: return "Ошибка записи · "+key+" · Повторить"
		if bits==7:
			if delivery<3 and i==2-delivery: return key+" · "+TASKS[delivery]
			return DIRECTIONS[delivery]
		if bits & (1<<i): return ROOMS[i]+" · Работает"
		return key+" · "+JOBS[i]
	var j := _resident(p)
	if j>=0:
		var title: String = "Курьер" if j%2 else STAFF[j>>1]
		if j==speaker and remaining>0.: return title+"\n"+speech
		return key+" · Поговорить · "+title
	if bits==7:
		if delivery==3: return DIRECTIONS[3]
		var target := POST+Vector3.RIGHT*100.*(2-delivery)
		var waypoint := target
		var lane := roundf(p.x/100.)*100.
		if p.z<62.:
			waypoint = Vector3(lane+9.,0,70)
		elif absf(p.x-target.x)>3.:
			if p.z>77.: waypoint = Vector3(lane,0,71)
			elif absf(p.z-70.)>2.: waypoint = Vector3(p.x,0,70)
			else: waypoint = Vector3(target.x,0,70)
		var delta: Vector3 = player.global_basis.inverse()*(waypoint-p)
		var arrow := ("↑" if delta.z<0 else "↓") if absf(delta.z)>absf(delta.x) else ("←" if delta.x<0 else "→")
		return DIRECTIONS[delivery]+"\n%s %d м · Улица мостов" % [arrow,roundi(p.distance_to(target))]
	var id := clampi(roundi(p.x/100.),0,2)
	var name_text: String = ROOMS[id]
	if p.x>0. and p.x<200. and absf(p.x-100.*id)>28.:
		return "Нижний город · Мост\n"+ROOMS[floori(p.x/100.)]+" ↔ "+ROOMS[ceili(p.x/100.)]
	if bits & (1<<id): return name_text+" · Работает\nМосты открыты · %d/2" % (int(bridges[0].visible)+int(bridges[1].visible))
	return name_text+" · Пульт в цехе\n"+JOBS[id]+" · %d м" % roundi(p.distance_to(POST+Vector3.RIGHT*100.*id))

func _next_stop(j: int) -> Vector3:
	var home := j>>1
	if j%2==0:
		return Vector3(100.*home-2.,-.09,[84.,76.,72.][goals[j]])
	var dest: int = destinations[home]
	return Vector3(100.*dest+(15. if goals[j] else -15.),-.09,69.+home)

func _advance(j: int):
	if j%2==0:
		goals[j] = (goals[j]+1)%3
		pauses[j] = 2.5
		return
	var home := j>>1
	var dest: int = destinations[home]
	var right: bool = goals[j]==1
	var crossing := dest if right else dest-1
	if crossing>=0 and crossing<2 and bridges[crossing].visible:
		destinations[home] += 1 if right else -1
	else:
		goals[j] = 1-goals[j]
	pauses[j] = 1.

func _process(_dt: float):
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var eye := to_local(camera.global_position)
	var forward := -camera.global_basis.z
	for room in workshops: room.update_view(eye,forward)

func _physics_process(dt: float):
	if city.scene.transit.opened: return
	var p := to_local(city.scene.player.global_position)
	remaining = maxf(0.,remaining-dt)
	if lanterns.visible: lanterns.position.y = sin(clock*1.3)*.26
	clock = fmod(clock+dt,TAU*10.)
	for i in 3:
		if (bits & (1<<i))==0 or absf(p.x-100.*i)>90.: continue
		match i:
			0: machines[i].rotation.y = clock*.7
			1: machines[i].rotation.z = -clock*.5
			2: machines[i].position.y = 3.65+sin(clock*2.)*1.45
	for j in actors.size():
		var actor := actors[j]
		var gap := p-actor.position
		actor.visible = gap.length_squared()<75.*75.
		var speed := 1.4 if j%2==0 else 2.
		if gap.length_squared()<3.61 or (j==speaker and remaining>0.):
			if gap.x*gap.x+gap.z*gap.z>.01: actor.rotation.y = atan2(-gap.x,-gap.z)
			speed = 0.
		elif pauses[j]>0.:
			pauses[j] -= dt
			speed = 0.
		else:
			var stop := _next_stop(j)
			var offset := stop-actor.position
			steps[j] += minf(speed*dt,offset.length())
			actor.position = actor.position.move_toward(stop,speed*dt)
			actor.rotation.y = atan2(-offset.x,-offset.z)
			if actor.position.is_equal_approx(stop): _advance(j)
		if actor.visible: actor.pose(steps[j],speed)
