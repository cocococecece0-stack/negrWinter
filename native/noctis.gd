extends Node3D
## Three courts linked by portals and the southern workshop streets.
const HUB := Vector3(16000,0,0)
const KEY := "noctis_seals"
const TITLES := ["Двор тишины","Звонница","Разлом"]
const SEALS := [Vector3(0,0,12),Vector3(-11,0,18),Vector3(11,0,10)]
const EXIT := Vector3(0,0,-31)
const BACK := Vector3(0,0,38)
const STONE := Color("555169")
const BRASS := Color("ba8a57")
const INK := Color("282637")
var city
var court := 0
var progress := 0
var bridges: Array[StaticBody3D] = []
var lights: Array[StandardMaterial3D] = []
var failed := false
const Belfry = preload("res://native/noctis_belfry.gd")
var tower: Belfry
const Streets = preload("res://native/noctis_streets.gd")
var streets := Streets.new()
var spill := preload("res://native/noctis_lighting.gd").new()

func visit(index: int):
	if tower and tower.riding: return
	if index<0 or index>mini(progress,2): return
	_arrive(index,false)

func _ensure_tower():
	if not tower:
		tower = Belfry.new()
		add_child(tower)
		tower.setup(self)
	tower.sync_roof()
	tower.visible = true
	spill.rebuild()

func setup(manager):
	city = manager
	position = HUB
	var saved = city.scene.world.progress.get(KEY,0)
	if saved is int or saved is float:
		if saved>=0 and saved<=4 and saved==int(saved): progress = int(saved)
	for i in 3: _build(i)
	add_child(streets)
	streets.setup(self)
	add_child(spill)
	spill.setup(self)
	_refresh()
	_arrive(mini(progress,2),false)

func _block(body, items: Array, at: Vector3, size: Vector3, tint: Color):
	items.append([at,size,tint,4])
	city._solid(body,at,size)

func _gate(body, items: Array, glow: Array, at: Vector3):
	for side in [-1,1]:
		_block(body,items,at+Vector3(side*3.,3.,0),Vector3(.9,6.,1.6),INK)
		glow.append([at+Vector3(side*2.48,3.,0),Vector3(.13,6.,1.66),Color.WHITE])
		for j in 5:
			items.append([at+Vector3(side*(2.8-j*.55),6.+j*.59,0),Vector3(1.26,.76,1.58),BRASS,3])
	items.append([at+Vector3.UP*9.,Vector3(1.,1.8,1.7),INK,4])
	glow.append([at+Vector3.UP*9.,Vector3(.35,1.1,1.8),Color.WHITE])

func _build(i: int):
	var body := StaticBody3D.new()
	add_child(body)
	body.position.x = 100.*i
	var stone := []
	var glow := []
	_block(body,stone,Vector3(0,-1.1,23),Vector3(38,2,46),STONE)
	_block(body,stone,Vector3(0,-1.1,-31),Vector3(18,2,16),STONE)
	for edge in [-1,1]:
		for j in 4:
			var base := Vector3(17.*edge,0,5.+11.*j)
			var h := 12.+(j+i*2)%4*5.
			_block(body,stone,base+Vector3.UP*(h*.5-3.),Vector3(3.,h+6.,4.),INK)
			for k in 5:
				var w := 4.-k*.82
				stone.append([base+Vector3.UP*(h+k*1.7),Vector3(w,1.8,w),STONE,4])
			glow.append([base+Vector3(-1.54*edge,h*.5,0),Vector3(.1,h*.72,.27),Color.WHITE])
			# Inverted spires below the broken skyline.
			for k in 4:
				stone.append([base+Vector3(edge*17.,23.+k*4.,0),Vector3(1.+k*3.,4.,1.+k*3.),INK,4])
		_block(body,stone,Vector3(edge*10.75,.58,.25),Vector3(16.5,1.35,.5),INK)
		_block(body,stone,Vector3(edge*5.75,.58,-23.25),Vector3(6.5,1.35,.5),INK)
	_gate(body,stone,glow,EXIT)
	if i>0: _gate(body,stone,glow,BACK)
	var seal: Vector3 = SEALS[i]+Vector3(2. if i!=1 else -2.,0,0)
	_block(body,stone,seal+Vector3(0,.45,-1.55),Vector3(1.6,1.1,1.),BRASS)
	for k in 3:
		glow.append([seal+Vector3(0,1.25+.36*k,-1.55),Vector3(1.1-k*.32,.19,.58),Color.WHITE])
	city._batch(body,stone,city.basic,true)
	var light := StandardMaterial3D.new()
	light.emission_enabled = true
	lights.append(light)
	city._batch(body,glow,light)
	var bridge := StaticBody3D.new()
	body.add_child(bridge)
	bridges.append(bridge)
	var deck := []
	_block(bridge,deck,Vector3(0,-.36,-11.5),Vector3(5,.52,23),INK)
	for edge in [-1,1]:
		_block(bridge,deck,Vector3(2.4*edge,.43,-11.5),Vector3(.2,1.1,23),BRASS)
	for j in 23:
		deck.append([Vector3(0,-.101,-j-.5),Vector3(4.5,.04,.88),STONE,4])
	city._batch(bridge,deck,city.basic)

func _refresh():
	streets.refresh()
	spill.rebuild()
	for i in 3:
		var on := progress>i
		bridges[i].visible = on
		bridges[i].collision_layer = 1 if on else 0
		lights[i].emission = Color("68f6ea") if on else Color("fd8742")
		lights[i].albedo_color = lights[i].emission

func _arrive(index: int, reverse: bool):
	court = index
	if court==1: _ensure_tower()
	elif tower:
		tower.hide()
		spill.rebuild()
	var p = city.scene.player
	p.position = HUB+Vector3(100.*court,1.,-27. if reverse else 33.)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI if reverse else 0.
	p.camera.rotation = Vector3.ZERO
	city.stream(p.position)
	update(p)

func _goal() -> Vector3:
	return SEALS[court] if progress==court else EXIT

func _near(player, target: Vector3) -> bool:
	var d: Vector3 = player.position-HUB-Vector3.RIGHT*100.*court-target
	return d.y>=0. and d.y<2.6 and Vector2(d.x,d.z).length()<2.3

func update(player):
	if player.position.y < -2.5:
		_arrive(court,false)
		return
	if player.position.z>=45. and player.position.y<3.:
		var district := clampi(roundi((player.position.x-HUB.x)/100.),0,mini(progress,2))
		if district!=court:
			court = district
			if court==1: _ensure_tower()
			elif tower:
				tower.hide()
				spill.rebuild()
		city.pin.visible = false
		return
	if court==1 and player.position.x>HUB.x+118.:
		city.pin.visible = false
		return
	city.pin.visible = progress!=4 or court<2
	city.pin.position = HUB+Vector3.RIGHT*100.*court+_goal()

func use(player) -> bool:
	if streets.use(player): return true
	if court==1 and tower.use(player): return true
	failed = false
	if court>0 and _near(player,BACK):
		_arrive(court-1,true)
		return true
	if not _near(player,_goal()): return false
	if progress>court and court<2:
		_arrive(court+1,false)
		return true
	if progress==4: return true
	var world = city.scene.world
	var existed: bool = world.progress.has(KEY)
	var previous = world.progress.get(KEY)
	world.progress[KEY] = progress+1
	if not world.save_world():
		if existed: world.progress[KEY] = previous
		else: world.progress.erase(KEY)
		failed = true
		return true
	progress += 1
	_refresh()
	update(player)
	return true

func status(player) -> String:
	var title := "Ноктис · "+str(TITLES[court])+"\n"
	var key := "Действие" if city.scene.get_node("TouchControls").enabled else "E"
	var info := streets.status(player,key)
	if info!="": return info
	if court==1 and (tower.riding or player.position.x>HUB.x+112.): return tower.status(player,key)
	if court>0 and _near(player,BACK): return title+key+" · Назад через врата"
	if progress==4 and court==2: return title+"Разлом закрыт · Карта → Звонница"
	if court==1 and player.position.z>19. and player.position.z<24.: title = "Звонница · Колокольня на востоке\n"
	var action := "Активировать печать" if progress==court else ("Пройти через врата" if court<2 else "Закрыть разлом")
	if _near(player,_goal()):
		if failed: return title+"Ошибка записи · "+key+" · Повторить"
		return title+key+" · "+action
	var delta: Vector3 = player.global_basis.inverse()*(city.pin.position-player.position)
	var arrow := ("↑" if delta.z<0 else "↓") if absf(delta.z)>absf(delta.x) else ("←" if delta.x<0 else "→")
	return title+"%s %d м · %s" % [arrow,roundi(delta.length()),action]
