extends RefCounted
## Pilot district. Metres relative to the city centre.
const HUB := Vector3(12000,0,0)
const ROUTE := [Vector3(0,0,18),Vector3(100,0,-18),Vector3(200,0,18)]
const STATIONS := ["Южные ворота","Северный причал","Восточная башня"]
const KEY := "xinhai_canal"
const IVORY := Color("e0d7b9")
const JADE := Color("327b80")
const RED := Color("ae4236")
const GOLD := Color("d9a352")
const Terminal = preload("res://native/xinhai_terminals.gd")
const Port = preload("res://native/xinhai_port.gd")
var riding := false
var mask := 0
var shape: Mesh
var cloth := StandardMaterial3D.new()
var roofs := preload("res://native/xinhai_roofs.gd").new()

func enabled(id: int) -> bool:
	return mask & (1<<id) != 0

func toggle(world, id: int) -> bool:
	var old = world.progress.get("xinhai_ports")
	var existed: bool = world.progress.has("xinhai_ports")
	var changed := mask ^ (1<<id)
	world.progress["xinhai_ports"] = changed
	if not world.save_world():
		if existed: world.progress["xinhai_ports"] = old
		else: world.progress.erase("xinhai_ports")
		return false
	mask = changed
	return true

func port(city) -> Port:
	var tile = city.tiles.get(city.center)
	return tile.get_node_or_null("Port") as Port if tile else null

func visit(city, id: int):
	if riding or id<0 or id>3: return
	var side := 1. if id%2==1 else -1.
	var dest := HUB+Vector3((id-1)*100+26,1.,side*20.)
	city.stream(dest)
	var player = city.scene.player
	player.position = dest
	player.velocity = Vector3.ZERO
	player.camera.rotation = Vector3.ZERO
	player.look_at(dest+Vector3(0,0,side),Vector3.UP)

var step := 0
var failed := false
var water := ShaderMaterial.new()

# Same smooth surface at arm's length. Share vertices between the two
# index buffers, skipping the zero-area triangles on the poles.
static func _walker_shape() -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	var data := sphere.get_mesh_arrays()
	if data[Mesh.ARRAY_VERTEX].size()!=77: return sphere
	var levels := {}
	for step in [1,2]:
		var indices := PackedInt32Array()
		for j in range(0,6,step):
			for i in range(0,10,step):
				var a: int = j*11+i
				var b: int = a+11*step
				if j!=0: indices.append_array(PackedInt32Array([a,a+step,b]))
				if j+step!=6: indices.append_array(PackedInt32Array([a+step,b+step,b]))
		if step==1: data[Mesh.ARRAY_INDEX] = indices
		else: levels[.099] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],levels)
	return mesh

func _init():
	shape = _walker_shape()
	cloth.vertex_color_use_as_albedo = true
	water.shader = preload("res://native/xinhai_canal.gdshader")
	var heights := PackedVector4Array()
	var rises := PackedVector4Array()
	var rng := RandomNumberGenerator.new()
	for cell in range(-4,5):
		rng.seed = 8831 + (120+cell)*997
		var row := Vector4.ZERO
		for n in 4: row[n] = _tower_height(rng)
		heights.append(row)
		var extra := Vector4.ZERO
		for n in 4:
			extra[n] = roofs.blocks.rise(roofs.blocks.style(Vector2i(cell,0),n))
		rises.append(extra)
	water.set_shader_parameter("rises",rises)
	water.set_shader_parameter("heights",heights)

func _tower_height(rng: RandomNumberGenerator) -> float:
	return rng.randi_range(8,26)*3.15

func restore(world):
	var bits = world.progress.get("xinhai_ports",0)
	mask = int(bits)&15 if bits is int or bits is float else 0
	var value = world.progress.get(KEY,0)
	step = clampi(int(value),0,ROUTE.size()) if value is int or value is float else 0
	failed = false

func target() -> Vector3:
	return HUB+ROUTE[mini(step,ROUTE.size()-1)]

func update(city, p: Vector3):
	city.pin.visible = step<ROUTE.size()
	city.pin.position = target()
	if not city.pin.visible or city.scene.transit.opened: return
	if p.distance_to(target())>2.:
		failed = false
		return
	if failed: return
	var world = city.scene.world
	var old = world.progress.get(KEY)
	var existed: bool = world.progress.has(KEY)
	world.progress[KEY] = step+1
	if not world.save_world():
		if existed: world.progress[KEY] = old
		else: world.progress.erase(KEY)
		failed = true
		return
	step += 1
	city.pin.visible = step<ROUTE.size()
	city.pin.position = target()

func _direction(player, goal: Vector3) -> String:
	var delta: Vector3 = goal-player.position
	delta.y = 0.
	var local: Vector3 = player.global_basis.inverse()*delta
	var arrow := ("↑" if local.z<0 else "↓") if absf(local.z)>absf(local.x) else ("←" if local.x<0 else "→")
	return "%s %d м" % [arrow,ceili(delta.length())]

func status(player, city) -> String:
	var line = city.line
	if line:
		var info: String = line.prompt(player)
		if info!="": return info
	var room := port(city)
	if room:
		var action := room.prompt(player)
		if action!="":
			var key := "Действие" if city.scene.get_node("TouchControls").enabled else "E"
			return "Синьхай · "+Port.NAMES[room.index]+"\n"+(action if room.moving or room.last_error>0. else key+" · "+action)
	if failed: return "Синьхай · Ошибка записи\nОтойди и вернись к маяку"
	if step==ROUTE.size():
		var bits: int = line.grid if line else 0
		var title := "Синьхай · Канал пройден\n"
		if bits==7: return "Синьхай · Сигнал передан · Ноктис открыт\nПавильоны · %d/4" % String.num_uint64(mask,2).count("1")
		var local_pos: Vector3 = player.position-HUB
		if absf(local_pos.z)>275. and absf(local_pos.x)<48.:
			var required := 1 if local_pos.z<0 else 2
			var stop := -300. if required==1 else 300.
			if (bits & required)==0: return title+"Подстанция · "+_direction(player,HUB+Vector3(-20,0,stop))
			if local_pos.x>13. and line:
				var name := "Полив" if required==1 else "Тельфер"
				return name+" · "+_direction(player,HUB+Vector3(24,0,stop))+" · Экспресс на западе"
			return title+"Экспресс → Канал"
		if bits==3: return title+"Канал · Пульт между платформами"
		return title+"Карта → Экспресс → "+("Сады" if (bits & 1)==0 else "Верфь")
	var delta: Vector3 = target()-player.position
	var local: Vector3 = player.global_basis.inverse()*delta
	var arrow := ("↑" if local.z<0 else "↓") if absf(local.z)>absf(local.x) else ("←" if local.x<0 else "→")
	return "Синьхай · %d/3 · %s\n%s  %d м · Переход по мосту" % [step+1,STATIONS[step],arrow,delta.length()]

func build(city, body, rng):
	var cell := Vector2i(roundi((body.position.x-HUB.x)/100.),roundi(body.position.z/100.))
	var street := []
	var towers := []
	var lock := cell==Vector2i.ZERO
	var barriers := [] if lock else street
	var canal: bool = body.position.z==0.
	if canal:
		roofs.span(body)
		roofs.quay.place(city,body,cell.x)
		city._batch(body,[[Vector3(0,-.7,0),Vector3(100,.1,20),JADE]],water)
		street.append([Vector3(0,-.18,0),Vector3(8,.18,20),Color("89928d"),4])
		city._solid(body,Vector3(0,-.18,0),Vector3(8,.18,20))
	else:
		street.append([Vector3(0,-.18,0),Vector3(100,.18,100),Color("98abac"),4])
		city._solid(body,Vector3(0,-.18,0),Vector3(100,.18,100))
	for side in [-1,1]:
		if canal:
			var bank := Vector3(0,-.59,side*30.)
			street.append([bank,Vector3(100,1,40),Color("929e98"),4])
			city._solid(body,bank,Vector3(100,1,40))
			for edge in [-1,1]:
				var rail := Vector3(edge*27.,.47,side*10.2)
				city._solid(body,rail,Vector3(46,1.2,.35))
				for h in [.1,.98]:
					barriers.append([rail+Vector3.UP*(h-.47),Vector3(46,.14,.26),GOLD,3])
				for j in 23:
					barriers.append([rail+Vector3(j*2.-22.,0,0),Vector3(.13,1,.13),RED,3])
			var fence := Vector3(side*3.88,.49,0)
			city._solid(body,fence,Vector3(.24,1.15,20))
			for h in [.12,.96]:
				barriers.append([Vector3(fence.x,h,0),Vector3(.22,.12,20),GOLD,3])
			for j in 11:
				barriers.append([Vector3(fence.x,.46,j*2-10),Vector3(.18,1.08,.18),RED,3])
			# Layered eaves above the promenade. Clear span through the marker.
			for edge in [-1,1]:
				var post := Vector3(edge*4.,2.4,side*18.)
				city._solid(body,post,Vector3(.55,5,.55))
				barriers.append([post,Vector3(.55,5,.55),RED,3])
		for edge in [-1,1]:
			var center := Vector3(edge*26.,0,side*(35. if canal else 26.))
			var height := _tower_height(rng)
			var plan := roofs.blocks.style(cell,int(edge>0)+2*int(side>0))
			var id := roundi((body.position.x-HUB.x)/100.)+1
			var hall: bool = canal and edge==1 and id>=0 and id<4 and side==(1 if id%2==1 else -1)
			if hall:
				var room := Port.new()
				room.name = "Port"
				body.add_child(room)
				room.position.x = 26.
				room.setup(city,id)
				roofs.hall(room,room.bank)
			roofs.blocks.block(city,body,towers,street,center,height,hall,plan)
	_avenue(city,body,street)
	if city.line:
		city.line.view.store_cell(body,street+barriers if lock else street,towers)
	var outside := []
	for part in body.get_children():
		if part is GeometryInstance3D: outside.append(part)
	body.set_meta("outside",outside)
	city._batch(body,street,city.basic)
	body.get_child(-1).name = "CanalStreet"
	if city.line: body.get_child(-1).material_override = city.line.view.paving
	city._batch(body,towers,roofs.blocks.palette.walls,true)
	body.get_child(-1).name = "CanalTowers"

func _avenue(city, body, items: Array):
	var z: float = body.position.z
	if body.position.x!=HUB.x: return
	# A double guide rail with a continuous open view down the centre.
	for edge in [-1,1]:
		items.append([Vector3(8.+edge,7.5,0),Vector3(.42,.56,100),JADE,3])
		items.append([Vector3(8.+edge,7.81,0),Vector3(.21,.08,100),GOLD,3])
	for offset in [-32.,-9.,17.,42.]:
		if z==0. and absf(offset)<20.: continue
		var post := Vector3(8,3.45,offset)
		items.append([post,Vector3(.84,7.1,.84),JADE,3])
		items.append([post+Vector3.UP*3.48,Vector3(3.6,.53,1.),GOLD,3])
		city._solid(body,post,Vector3(.84,7.1,.84))
	if z==0. or absf(z)==300.:
		var stop := 1 if z==0. else (0 if z<0 else 2)
		Terminal.place(body,stop,roofs.stations)
		var platform := 32. if z==0. else 0.
		city._solid(body,Vector3(8 if z==0. else -20,1.4,platform-1.3),Vector3(2.4,3.,.38))
		for side in [-1,1]:
			for edge in [-1,1]:
				city._solid(body,Vector3(8.+side*4.4,4.,platform+edge*5.),Vector3(.28,8.,.28))
	if absf(z)!=300.: return
	# Keep the east-west route from the platforms to the substations clear.
	for side in [-1,1]:
		var foot := Vector3(-20,0,side*7.)
		if z<0.:
			for j in 5:
				var planter := foot+Vector3((j-2)*6.,.34,0)
				items.append([planter,Vector3(4.8,.86,3.4),IVORY,4])
				city._solid(body,planter,Vector3(4.8,.86,3.4))
				for k in 5:
					var h := 1.6+float((k*7+j*3)%6)*.56
					items.append([planter+Vector3(k*.72-1.44,h*.5,0),Vector3(.15,h,.16),JADE,3])
					items.append([planter+Vector3(k*.72-1.44,h,.2),Vector3(.69,.45,1.3),Color("548454"),0])
		else:
			for j in 3:
				var leg := foot+Vector3((j-1)*12.,6.,0)
				items.append([leg,Vector3(1.25,12.2,1.25),RED,3])
				city._solid(body,leg,Vector3(1.25,12.2,1.25))
				items.append([leg+Vector3.UP*6.,Vector3(1.3,1.1,16.),GOLD,3])
			items.append([foot+Vector3.UP*11.,Vector3(32,.8,1.4),RED,3])
			for j in 4:
				var cargo := foot+Vector3(-9.+j*6.,1.,0)
				items.append([cargo,Vector3(4.8,2.18,3.),JADE if j%2 else GOLD,3])
				city._solid(body,cargo,Vector3(4.8,2.18,3.))
