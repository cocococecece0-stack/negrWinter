extends RefCounted
## Pilot district. Metres relative to the city centre.
const HUB := Vector3(12000,0,0)
const ROUTE := [Vector3(0,0,18),Vector3(100,0,-18),Vector3(200,0,18)]
const STATIONS := ["Южные ворота","Северный причал","Восточная башня"]
const KEY := "xinhai_canal"
const JADE := Color("327b80")
const RED := Color("ae4236")
const GOLD := Color("d9a352")
const Port = preload("res://native/xinhai_port.gd")
var riding := false
var mask := 0
var shape := SphereMesh.new()
var cloth := StandardMaterial3D.new()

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
var water := StandardMaterial3D.new()

func _init():
	shape.radial_segments = 10
	shape.rings = 5
	cloth.vertex_color_use_as_albedo = true
	water.albedo_color = Color("185667")
	water.roughness = .13
	water.metallic = .35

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

func status(player, city) -> String:
	var room := port(city)
	if room:
		var action := room.prompt(player)
		if action!="":
			var key := "Действие" if city.scene.get_node("TouchControls").enabled else "E"
			return "Синьхай · "+Port.NAMES[room.index]+"\n"+(action if room.moving or room.last_error>0. else key+" · "+action)
	if failed: return "Синьхай · Ошибка записи\nОтойди и вернись к маяку"
	if step==ROUTE.size(): return "Синьхай · Канал пройден\nПавильоны · %d/4" % String.num_uint64(mask,2).count("1")
	var delta: Vector3 = target()-player.position
	var local: Vector3 = player.global_basis.inverse()*delta
	var arrow := ("↑" if local.z<0 else "↓") if absf(local.z)>absf(local.x) else ("←" if local.x<0 else "→")
	return "Синьхай · %d/3 · %s\n%s  %d м · Переход по мосту" % [step+1,STATIONS[step],arrow,delta.length()]

func build(city, body, rng):
	var street := []
	var towers := []
	var canal: bool = body.position.z==0.
	if canal:
		city._batch(body,[[Vector3(0,-.7,0),Vector3(100,.1,20),JADE]],water)
		street.append([Vector3(0,-.18,0),Vector3(8,.18,20),GOLD,4])
		city._solid(body,Vector3(0,-.18,0),Vector3(8,.18,20))
	else:
		street.append([Vector3(0,-.18,0),Vector3(100,.18,100),Color("98abac"),4])
		city._solid(body,Vector3(0,-.18,0),Vector3(100,.18,100))
	for side in [-1,1]:
		if canal:
			var bank := Vector3(0,-.59,side*30.)
			street.append([bank,Vector3(100,1,40),Color("b5bcb2"),4])
			city._solid(body,bank,Vector3(100,1,40))
			for edge in [-1,1]:
				var rail := Vector3(edge*27.,.47,side*10.2)
				city._solid(body,rail,Vector3(46,1.2,.35))
				for h in [.1,.98]:
					street.append([rail+Vector3.UP*(h-.47),Vector3(46,.14,.26),GOLD,3])
				for j in 23:
					street.append([rail+Vector3(j*2.-22.,0,0),Vector3(.13,1,.13),RED,3])
			var fence := Vector3(side*3.88,.49,0)
			city._solid(body,fence,Vector3(.24,1.15,20))
			for h in [.12,.96]:
				street.append([Vector3(fence.x,h,0),Vector3(.22,.12,20),GOLD,3])
			for j in 11:
				street.append([Vector3(fence.x,.46,j*2-10),Vector3(.18,1.08,.18),RED,3])
			# Layered eaves above the promenade. Clear span through the marker.
			for edge in [-1,1]:
				var post := Vector3(edge*4.,2.4,side*18.)
				city._solid(body,post,Vector3(.55,5,.55))
				street.append([post,Vector3(.55,5,.55),RED,3])
			for k in 3:
				street.append([Vector3(0,5+k*.54,side*18.),Vector3(12-k*2.,.44,4.-k*.75),JADE if k!=1 else GOLD,3])
		for edge in [-1,1]:
			var center := Vector3(edge*26.,0,side*(35. if canal else 26.))
			var height: float = rng.randi_range(8,26)*3.15
			var tint := JADE if side==edge else Color("506687")
			var id := roundi((body.position.x-HUB.x)/100.)+1
			if canal and edge==1 and id>=0 and id<4 and side==(1 if id%2==1 else -1):
				var room := Port.new()
				room.name = "Port"
				body.add_child(room)
				room.position.x = 26.
				room.setup(city,id)
				var upper := Vector3(26,height-6.,20)
				var pos := center+Vector3.UP*(height*.5+2.91)
				towers.append([pos,upper,tint])
				city._solid(body,pos,upper)
			else:
				var size := Vector3(26,height,20)
				towers.append([center+Vector3.UP*(height*.5-.09),size,tint])
				city._solid(body,center+Vector3.UP*(height*.5-.09),size)
			for k in 3:
				var y := height+k*3.15
				var w := 24.-k*5.
				towers.append([center+Vector3.UP*(y+1.48),Vector3(w,3.15,w*.72),tint])
				street.append([center+Vector3.UP*y,Vector3(w+1.,.3,w*.72+1.),GOLD,3])
	city._batch(body,street,city.basic)
	city._batch(body,towers,city.tower_material)
