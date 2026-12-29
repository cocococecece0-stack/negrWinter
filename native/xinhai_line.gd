extends Node3D
## The car belongs to the city visit, stations belong to streamed cells.
const Walker = preload("res://native/aurelia_walker.gd")
const STOPS := [-300.,32.,300.]
const TITLES := ["Север · Сады","Канал","Юг · Верфь"]
const INK := Color("163945")
const JADE := Color("328177")
const RED := Color("bc503c")
const GOLD := Color("eeb865")
const BONE := Color("e0d7b9")
const KEY := "xinhai_grid"
const HEIGHT := 8.
const Passage = preload("res://native/transport/passage.gd")
const TIME := Passage.EXPRESS
var audio := preload("res://native/transport/audio.gd").new()
var entry := Vector3.ZERO
var display := Label3D.new()
const Landing = preload("res://native/transport/landing.gd")
var landings: Array[Landing] = []
const Yard = preload("res://native/xinhai_yard.gd")
var yards: Array[Yard] = []
var machines := 0
var city
var car := Node3D.new()
var passenger := Walker.new()
var signs: Array[Label3D] = []
var gates: Array[Node3D] = []
var lamps: Array[StandardMaterial3D] = []
var grid := 0
var station := 1
var destination := 1
var elapsed := 0.
var aboard := false
var error := 0.

var sky := preload("res://native/xinhai_sky.gd").new()

func set_sky(index: int):
	sky.select(index)

func cycle_time():
	set_sky(sky.mode+1)

func _unhandled_key_input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F6 and not city.scene.transit.opened:
		cycle_time()
		get_viewport().set_input_as_handled()

func setup(manager):
	city = manager
	add_child(sky)
	sky.setup(manager)
	view.setup(self)
	var stored = city.scene.world.progress.get(KEY,0)
	if stored is int or stored is float:
		var bits := int(stored)
		if bits in [0,1,2,3,7]: grid = bits
	var saved = city.scene.world.progress.get(Yard.KEY,0)
	if saved is int or saved is float: machines = int(saved) & grid & 3
	for i in [0,2]:
		var yard := Yard.new()
		add_child(yard)
		yard.position.z = STOPS[i]
		yard.setup(city,1 if i==0 else 2)
		yards.append(yard)
	add_child(car)
	car.position = Vector3(8,HEIGHT,STOPS[station])
	var frame := [
		[Vector3(-.688,.067,-2.21),Vector3(.362,.134,.85),INK,3],
		[Vector3(0,-.16,0),Vector3(3.1,.32,10.),INK,3],
		[Vector3(0,2.91,0),Vector3(3.2,.23,10.),BONE,3],
		[Vector3(0,3.16,0),Vector3(2.,.3,5.),JADE,3]]
	for side in [-1,1]:
		frame.append([Vector3(0,.46,4.9*side),Vector3(3.,.92,.18),JADE,3])
		frame.append([Vector3(0,2.59,4.9*side),Vector3(3.,.42,.18),INK,3])
		for edge in [-1,1]:
			frame.append([Vector3(edge*.98,.55,side*5.),Vector3(.58,.16,.08),GOLD,3])
			frame.append([Vector3(edge*1.46,.44,side*3.),Vector3(.17,.9,3.94),JADE,3])
			frame.append([Vector3(edge*1.13,.28,side*3.),Vector3(.62,.56,3.3),RED,3])
			for z in [1.,3.,4.85]:
				frame.append([Vector3(edge*1.46,1.45,side*z),Vector3(.13,2.85,.13),INK,3])
		var gate := Node3D.new()
		car.add_child(gate)
		gates.append(gate)
		var leaves := []
		for x: float in [-1.66,1.66]:
			leaves.append([Vector3(x,.44,0),Vector3(.072,.88,1.),GOLD,3])
			leaves.append([Vector3(x,1.57,side*.45),Vector3(.07,1.44,.1),INK,3])
			leaves.append([Vector3(x,2.25,0),Vector3(.07,.12,1.),INK,3])
			leaves.append([Vector3(x,1.15,-side*.46),Vector3(.07,2.3,.065),JADE,3])
		city._batch(gate,leaves,city.basic)
	car.add_child(display)
	display.position = Vector3(0,2.38,-4.78)
	display.pixel_size = .005
	display.font_size = 42
	display.visibility_range_end = 18.
	display.text = TITLES[station]
	city._batch(car,frame,city.basic)
	city.canal.Terminal.carriage(car)
	preload("res://native/transport/carriage.gd").install(car,"ExpressRack","Luggage",44.)
	preload("res://native/transport/river.gd").express(self)
	car.add_child(passenger)
	passenger.setup(RED,7,"Dock")
	passenger.rotation.y = PI*.5
	for i in 3: _station(i)
	_refresh()
	_pose(0.)
	var surfaces := preload("res://native/xinhai_surfaces/visit.gd").new()
	surfaces.name = "Surfaces"
	surfaces.city = city
	add_child(surfaces)

func _label(at: Vector3, angle: float, size: float) -> Label3D:
	var label := Label3D.new()
	add_child(label)
	label.position = at
	label.rotation.y = angle
	label.font_size = 48
	label.pixel_size = size
	label.outline_size = 10
	label.visibility_range_end = 74.
	label.double_sided = true
	return label

func _station(i: int):
	var z: float = STOPS[i]
	var pad := Vector3(8,0,z)
	var console := Vector3(-20 if i!=1 else 8,0,z)
	var metal := []
	var landing := Landing.new()
	landings.append(landing)
	for side in [-1,1]:
		var x: float = side*3.4
		var color := JADE if side<0 else RED
		metal.append([pad+Vector3(x,-.065,0),Vector3(3.1,.045,4.),color,3])
		metal.append([pad+Vector3(x,3.25,-2.35),Vector3(3.9,.7,.3),INK,3])
		var board := _label(pad+Vector3(x,3.26,-2.17),0.,.006)
		board.text = TITLES[0 if side<0 else 2] if i==1 else TITLES[1]
		for edge in [-1,1]:
			metal.append([pad+Vector3(x+side,4.,edge*5.),Vector3(.28,8.,.28),INK,3])
		landing.fit(metal,pad,side,GOLD,INK)
	metal.append([pad+Vector3(3.2,11.25,0),Vector3(3.5,.3,12.),JADE,3])
	metal.append([console+Vector3(0,1.4,-1.3),Vector3(2.4,3.,.38),INK,3])
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	lamps.append(mat)
	city._batch(self,[[console+Vector3(0,2.68,-1.06),Vector3(2.3,.16,.1),BONE]],mat)
	signs.append(_label(console+Vector3(0,1.6,-1.),0.,.004))
	city._batch(self,metal,city.basic)
	landing.batch = get_child(-1).multimesh

func _refresh():
	for yard in yards: yard.refresh(grid,machines)
	for i in 3:
		var active := _lit(i)
		lamps[i].emission = Color("43ffcd") if active else Color("ff8c32")
		signs[i].text = TITLES[i]+"\n"+("В сети" if active else "Нет связи")

func _lit(i: int) -> bool:
	return (grid & [1,4,2][i])!=0

func moving() -> bool:
	return station!=destination

func _pose(t: float, dt := 0.):
	var door := Passage.gates(t)
	for i in 2: gates[i].position.z = (-1. if i==0 else 1.)*(.5+1.06*door)
	# Walk through the open gate, leave the player's lane, turn in the
	# aisle and settle on the existing port bench. Reverse for disembarkation.
	var s := minf(t,TIME-t)
	var board := smoothstep(.12,1.39,s)
	var aisle := smoothstep(1.39,2.85,s)
	var sit := smoothstep(3.46,4.35,s)
	var old := passenger.position
	var height := .56-.454*passenger.scale.y
	var retreat := (.422*sin(1.383*sit)+.02*cos(1.383*sit)-.02)*passenger.scale.y
	passenger.position = Vector3(3.2-3.91*board-retreat,height*sit,-.54-1.67*aisle)
	var yaw := PI*.5*(1.-smoothstep(1.19,1.68,s)-smoothstep(2.75,3.43,s))
	if t>TIME*.5: yaw = -PI-yaw
	passenger.rotation.y = yaw
	passenger.sit_fraction = sit
	var travel := 3.91*board+1.67*aisle
	var speed := 0. if dt<=0. or s==0. or s>=2.85 else old.distance_to(passenger.position)/dt
	passenger.pose(travel if t<TIME*.5 else 11.16-travel,speed)

func _physics_process(dt: float):
	if city.scene.transit.opened: return
	for yard in yards:
		yard.advance(dt,yard.to_local(city.scene.player.global_position))
	error = maxf(0.,error-dt)
	if not moving(): return
	_move_car(dt)

func _move_car(dt: float):
	elapsed = clampf(elapsed+city.journey.delta_for(self,dt),0.,TIME)
	var t := Passage.travel(elapsed,TIME,Passage.LOCK)
	var last_z := car.position.z
	car.position.z = lerpf(STOPS[station],STOPS[destination],t)
	_pose(elapsed,dt)
	if dt>0.: audio.carriage(car,(car.position.z-last_z)/dt,Passage.gates(elapsed))
	var player = city.scene.player
	if aboard:
		var side := signf(entry.x-8.)
		if elapsed<=Passage.CLOSE: landings[station].raise_pad(side,elapsed)
		elif elapsed<Passage.LOCK: landings[station].raise_pad(side,(Passage.LOCK-elapsed)*2.1)
		else: landings[station].raise_pad(side,0.)
		if elapsed>TIME-Passage.LOCK:
			landings[destination].raise_pad(-1.,minf(TIME-elapsed,(elapsed-TIME+Passage.LOCK)*2.2))
		player.global_position = to_global(Passage.express_rider(elapsed,entry,car.position.z))
	if elapsed<TIME: return
	station = destination
	if aboard:
		player.velocity = Vector3.ZERO
		player.set_physics_process(true)
		aboard = false
		city.canal.riding = false

func _near(p: Vector3) -> int:
	if p.y<0. or p.y>2.5: return -1
	for i in 3:
		if absf(p.z-STOPS[i])>2.: continue
		if absf(p.x-(8. if i==1 else -20.))<1.6: return 3+i
		if absf(absf(p.x-8.)-3.4)<1.6: return i
	return -1

func _next(i: int, x: float) -> int:
	return i if i!=station else departure(i,x)

static func departure(i: int, x: float) -> int:
	return (0 if x<8. else 2) if i==1 else 1

func _site(player) -> Yard:
	for yard in yards:
		if yard.near(yard.to_local(player.global_position)): return yard
	return null

func prompt(player) -> String:
	if error>0.: return "Ошибка записи · повтори действие"
	var p := to_local(player.global_position)
	var id := _near(p)
	if moving() and (aboard or id>=0 and id<3):
		return "Экспресс · %s · %d с" % [TITLES[destination],ceili(TIME-elapsed)]
	var key := "Действие" if city.scene.get_node("TouchControls").enabled else "E"
	var yard := _site(player)
	if yard:
		if (grid & yard.bit)==0: return yard.title+" · Сначала подключи подстанцию на западе"
		return key+" · "+yard.title+(" · Выключить" if yard.running else " · Запустить")
	if id<0: return ""
	if id<3:
		return key+" · "+("Вызвать экспресс" if station!=id else "Ехать · "+TITLES[_next(id,p.x)])
	if city.canal.step<3: return "Сначала пройди три маяка канала"
	if _lit(id-3): return "Сигнал передан" if grid==7 else "Подстанция в сети"
	if id==4 and grid!=3: return "Подключи подстанции в Садах и на Верфи"
	return key+(" · Передать сигнал" if id==4 else " · Подключить подстанцию")

func use(player) -> bool:
	if city.canal.riding: return true
	var p := to_local(player.global_position)
	var id := _near(p)
	var yard := _site(player)
	if yard:
		if (grid & yard.bit)!=0:
			var changed := machines ^ yard.bit
			if _save(Yard.KEY,changed):
				machines = changed
				_refresh()
		return true
	if id<0: return false
	if id>=3:
		if city.canal.step<3 or _lit(id-3) or (id==4 and grid!=3): return true
		var next := grid | int([1,4,2][id-3])
		if not _save(KEY,next): return true
		grid = next
		_refresh()
		return true
	if moving(): return true
	destination = _next(id,p.x)
	display.text = TITLES[destination]
	entry = p
	elapsed = 0.
	aboard = station==id
	if aboard:
		city.canal.riding = true
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		player.rotation.y = PI if destination>station else 0.
		player.camera.rotation = Vector3.ZERO
		city.journey.start(self,"express",entry,station,destination)
	return true

func _save(key: String, value: int) -> bool:
	var world = city.scene.world
	var existed: bool = world.progress.has(key)
	var old = world.progress.get(key)
	world.progress[key] = value
	if not world.save_world():
		if existed: world.progress[key] = old
		else: world.progress.erase(key)
		error = 2.
		return false
	error = 0.
	return true

var view := preload("res://native/xinhai_view.gd").new()

func _process(_delta: float):
	var camera := get_viewport().get_camera_3d()
	if city and camera: view.update(self,camera)
