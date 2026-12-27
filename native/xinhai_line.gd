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
const TIME := 10.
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

func setup(manager):
	city = manager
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
		city._batch(gate,[[Vector3(1.45,.44,0),Vector3(.15,.88,1.),GOLD,3],
			[Vector3(1.45,1.7,side*.45),Vector3(.13,2.2,.1),INK,3]],city.basic)
	city._batch(car,frame,city.basic)
	city.canal.Terminal.carriage(car)
	car.add_child(passenger)
	passenger.setup(city.canal.shape,city.canal.cloth,RED,7)
	passenger.rotation.y = PI*.5
	for i in 3: _station(i)
	_refresh()
	_pose(0.)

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
	for side in [-1,1]:
		var x: float = side*3.4
		var color := JADE if side<0 else RED
		metal.append([pad+Vector3(x,-.065,0),Vector3(3.1,.045,4.),color,3])
		metal.append([pad+Vector3(x,3.25,0),Vector3(3.9,.7,.3),INK,3])
		var board := _label(pad+Vector3(x,3.26,.18),0.,.006)
		board.text = TITLES[0 if side<0 else 2] if i==1 else TITLES[1]
		for edge in [-1,1]:
			metal.append([pad+Vector3(x+side,4.,edge*5.),Vector3(.28,8.,.28),INK,3])
	metal.append([pad+Vector3(3.2,7.8,0),Vector3(3.2,.38,12.),GOLD,3])
	metal.append([pad+Vector3(3.2,11.25,0),Vector3(3.5,.3,12.),JADE,3])
	metal.append([console+Vector3(0,1.4,-1.3),Vector3(2.4,3.,.38),INK,3])
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	lamps.append(mat)
	city._batch(self,[[console+Vector3(0,2.68,-1.06),Vector3(2.3,.16,.1),BONE]],mat)
	signs.append(_label(console+Vector3(0,1.6,-1.),0.,.004))
	city._batch(self,metal,city.basic)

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

func _pose(t: float):
	var door := smoothstep(0.,1.25,t)*(1.-smoothstep(TIME-1.25,TIME,t))
	for i in 2: gates[i].position.z = (-1. if i==0 else 1.)*(1.55-door)
	var walk := smoothstep(0.,1.,t)-smoothstep(TIME-1.,TIME,t)
	passenger.position = Vector3(3.2-3.85*walk,0,0)
	passenger.rotation.y = PI*.5 if t<TIME*.5 else -PI*.5
	passenger.pose(3.85*walk,1.5 if walk>0. and walk<1. else 0.)

func _physics_process(dt: float):
	if city.scene.transit.opened: return
	for yard in yards:
		yard.advance(dt,yard.to_local(city.scene.player.global_position))
	error = maxf(0.,error-dt)
	if not moving(): return
	elapsed = minf(TIME,elapsed+dt)
	var t := smoothstep(1.4,TIME-1.4,elapsed)
	car.position.z = lerpf(STOPS[station],STOPS[destination],t)
	_pose(elapsed)
	var player = city.scene.player
	if aboard: player.global_position = car.global_position+Vector3(.3,.92,0)
	if elapsed<TIME: return
	station = destination
	if aboard:
		player.global_position = global_position+Vector3(4.6,.92,STOPS[station])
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
	if i!=station: return i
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
	elapsed = 0.
	aboard = station==id
	if aboard:
		city.canal.riding = true
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		player.rotation.y = PI if destination>station else 0.
		player.camera.rotation = Vector3.ZERO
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

var last_eye := Vector3.INF
var last_center := Vector2i(-999,-999)

func _process(_delta: float):
	if not city: return
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var eye := camera.global_position
	if last_center==city.center and last_eye.distance_squared_to(eye)<4.: return
	last_eye = eye
	last_center = city.center
	# Switch only beyond the parallax range of every lot in the tile.
	for tile in city.tiles.values():
		var batch := tile.get_node_or_null("CanalTowers") as MultiMeshInstance3D
		if not batch: continue
		var d: Vector3 = (eye-tile.global_position).abs()
		var close := Vector2(maxf(0.,d.x-41.),maxf(0.,d.z-46.)).length_squared()<90.*90.
		var material: Material = city.tower_material if close else city.canal.roofs.blocks.distance_mat
		if batch.material_override!=material: batch.material_override = material
