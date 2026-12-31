extends Node3D
## A streamed work surface. No city owns a competing inventory or physics loop.
const Stock = preload("res://native/streetside/stock.gd")
const Maps = preload("res://native/morozov_surface_detail.gd")
const Visual = preload("res://native/morozov_visual_profile.gd")
const ROOT := "res://assets/interior_world/"
const Profiles = preload("profiles.gd")
const LAMP := ["Task","Opal","Lantern","Votive"]
const ITEMS := [
	["salon","Pot",.255,"Ваза","На глазури видны следы гончарного круга."],
	["salon","Tea",.436,"Чайный сервиз","Тонкий фарфор. Чашки подобраны к чайнику."],
	["dock","Spanner",.315,"Разводной ключ","Накатка винта позволяет подогнать губки под гайку."],
	["guild","Mallet",.362,"Киянка","Деревянный боёк бережёт кромку заготовки."],
	["guild","Taper",.295,"Подсвечник","Широкая чаша у основания собирает воск."],
	["tray","Pastry",.20,"Круассан","На изломе видны тонкие слои теста."],
	["tray","Ledger",.365,"Блокнот","На сгибе тетради видна металлическая пружина."],
	["tray","Drill",.485,"Ручная дрель","Ведущая шестерня передаёт вращение на патрон."],
	["tray","Compass",.143,"Компас","Под откидной крышкой видна шкала сторон света."],
	["atelier","Codices",.237,"Переплёт","Тиснение на корешках различается. Кромки страниц потемнели."]
]
const SELECTION := [[0,1,5,7],[6,5,0,8,6,0,6,1],[7,1,8,2],[4,8,9]]
const ACTIONS := ["drawer","lamp","study","case"]
const TIMES := [.38,.21,.46,.41]
const PROMPTS := [["Выдвинуть ящик","Задвинуть ящик"],["Включить лампу","Погасить лампу"]]
const LIGHTS := [Color("ffcf94"),Color("ffe2be"),Color("ffbc74"),Color("ffac62")]
const EXTENT := [Vector3(.6,.145,.125),Vector3(.176,.305,.18),Vector3(.26,.2,.225),Vector3(.204,.24,.152)]
var fittings:=preload("homes/workrooms.gd").new()
var stock := preload("stockroom.gd").new()
var counter := false
var seat
var key: String
var area: int
var item: Array
var world
var desk: MeshInstance3D
var slide: MeshInstance3D
var lamp: MeshInstance3D
var shutter: MeshInstance3D
var prop := Node3D.new()
var housing: StaticBody3D
var bulb: OmniLight3D
var skin := ShaderMaterial.new()
var progress := [0.,0.,0.,0.]
var target := [false,false,false,false]
var dirty := true
var far := false
var power := true
var inspected := false
var level := 0.
var contact: Callable

func build(data: Dictionary, persistence, distant: bool):
	name = "Joinery"
	global_transform = data.pose
	key = "interior_v1/"+data.key+"/"
	area = data.city
	world = persistence
	counter = data.has("sample")
	item = ITEMS[data.sample] if counter else ITEMS[SELECTION[area][data.variant]]
	prop.name = item[1]
	add_child(prop)
	prop.add_child(MeshInstance3D.new())
	if not counter:
		_joinery(data,distant)
	add_child(stock)
	stock.install(data,world,distant)
	fittings.fit(self,data)
	set_distance(distant)
	for i in ACTIONS.size():
		if counter and i!=2: continue
		var id: String = key+ACTIONS[i]
		if world.states.has(id):
			_register(i)
			_changed(id,world.states[id])
		progress[i] = float(target[i])
	world.state_changed.connect(_changed)

func _joinery(data: Dictionary, distant: bool):
	far = distant
	housing = StaticBody3D.new()
	bulb = OmniLight3D.new()
	skin.shader = preload("res://native/interior_world/surfaces.gdshader")
	for channel in ["diff","nor_gl","arm"]:
		skin.set_shader_parameter(channel,Maps.vram_plate(ROOT+channel+".jpg",channel=="nor_gl"))
	skin.set_shader_parameter("shade",data.shade)
	desk = _mesh(self,Profiles.choose(data))
	slide = _mesh(self,"Slide")
	shutter = _mesh(self,"Shutter")
	shutter.position = Vector3(-.877,1.528,-.069)
	lamp = _mesh(self,LAMP[area])
	lamp.position = Vector3(.612,.85,-.069)
	bulb.light_color = LIGHTS[area]
	bulb.shadow_enabled = false
	bulb.omni_range = 2.25
	bulb.position = lamp.position+Vector3(0,.34,.135)
	bulb.light_energy = 0.
	add_child(bulb)
	if item[0]=="salon" or area==3 or (area==1 and data.variant!=3) or data.key=="morozov/shop" or data.key=="xinhai/2":
		seat = preload("res://native/interior_world/seat.gd").new()
		add_child(seat)
		seat.install(area,data.variant)
	add_child(housing)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.96,.85,.8)
	collider.shape = box
	collider.position.y = .425
	housing.add_child(collider)
	Profiles.sideboard(housing,desk.name)

func _mesh(node: Node, title: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.material_override = skin
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(instance)
	return instance

func set_distance(distant: bool):
	far = distant
	fittings.update(far,level)
	if stock.far!=far: stock.rebuild(far)
	var tier := "mobile_far" if far else ("mobile" if Visual.mobile() else "pc")
	if not counter:
		var model: Node = load(ROOT+tier+".glb").instantiate()
		desk.mesh = Profiles.geometry(desk.name,far)
		for instance in [slide,lamp,shutter]:
			instance.mesh = model.find_child(instance.name,true,false).mesh
		if seat:
			var swivel: bool = area!=3 and item[0]=="tray"
			seat.set_distance(far,model.find_child("Swivel",true,false).mesh if swivel else null)
		model.free()
	var exhibit: MeshInstance3D = prop.get_child(0)
	exhibit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stock.service:
		exhibit.mesh = stock.service
		exhibit.material_override = stock.finish
	elif item[0]=="atelier":
		var kit = preload("res://assets/noctis/kit.gd")
		exhibit.material_override = kit.Finish.stock("atelier")
		exhibit.mesh = kit.mesh("PR_"+item[1],far,"atelier")
	elif item[0]=="tray":
		var samples: Node = load(ROOT+"tray_"+tier+".glb").instantiate()
		exhibit.mesh = samples.find_child(item[1],true,false).mesh
		samples.free()
		if not exhibit.material_override:
			var material := ORMMaterial3D.new()
			material.albedo_texture = Maps.vram_plate(ROOT+"tray_diff.jpg")
			material.normal_enabled = true
			material.normal_texture = Maps.vram_plate(ROOT+"tray_nor_gl.jpg",true)
			material.orm_texture = Maps.vram_plate(ROOT+"tray_arm.jpg")
			material.ao_enabled = true
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			exhibit.material_override = material
	else:
		var finish := Stock._material(item[0])
		exhibit.material_override = finish
		exhibit.mesh = finish.get_meta(item[1]+("Far" if far else ""))
	var aabb := exhibit.mesh.get_aabb()
	var factor: float = (.55 if stock.service else item[2])/aabb.size[aabb.size.max_axis_index()]
	exhibit.scale = Vector3.ONE*factor
	exhibit.position = -Vector3(aabb.get_center().x,aabb.position.y,aabb.get_center().z)*factor
	dirty = true

func _register(i: int):
	var id: String = key+ACTIONS[i]
	if not world.objects.has(id):
		world.register_object(id,[slide,lamp,prop,shutter][i],1.)

func _exit_tree():
	if not is_instance_valid(world): return
	if world.state_changed.is_connected(_changed): world.state_changed.disconnect(_changed)
	for action in ACTIONS: world.objects.erase(key+action)

func _changed(id: String, state: Dictionary):
	if not id.begins_with(key): return
	var i := ACTIONS.find(id.get_file())
	if i<0: return
	target[i] = state.get("active",false)
	if i==2: inspected = state.get("examined",false)
	dirty = true

func activate(i: int, rewind: bool) -> bool:
	if i==5: return stock.use(rewind)
	var id: String = key+ACTIONS[i]
	if rewind: return world.rewind_object(id)
	# Walking through an unvisited gallery creates no save records.
	_register(i)
	var state: Dictionary = world.states[id].duplicate()
	state.active = not target[i]
	if i==2: state.examined = true
	return world.set_object_state(id,state)

func prompt(i: int) -> String:
	if i==6: return "Встать" if stock.extra.sitting else "Сесть у стола"
	if i==5: return stock.prompt()
	if i==4: return "Встать" if seat.sitting else "Сесть"
	if i==3: return "Закрыть шкафчик" if target[i] else "Открыть шкафчик"
	if i==2:
		if target[i]: return item[4]+"  ·  Положить на место"
		return ("Осмотреть ещё раз" if inspected else "Осмотреть")+"  ·  "+item[3]
	if i==1 and not power: return PROMPTS[i][int(target[i])]+"  ·  Нет питания"
	return PROMPTS[i][int(target[i])]

func point(i: int) -> Vector3:
	if i==5: return stock.front.transform*stock.handle
	if i==0: return slide.position+Vector3(0,.65,.39)
	if i==1: return lamp.position+Vector3.UP*.236
	if i==3: return shutter.transform*Vector3(.252,.222,.024)
	return prop.position+Vector3.UP*.088

func aim(player) -> int:
	if not (seat and seat.sitting):
		if stock.seating(player): return 6
		if stock.aim(player): return 5
	var ray: RayCast3D = player.ray
	var start := to_local(ray.global_position)
	if start.z<.42 or start.length_squared()>14.: return -1
	ray.force_raycast_update()
	var distance := 2.35
	if ray.is_colliding() and seat and ray.get_collider()==seat and ray.global_position.distance_to(ray.get_collision_point())<2.11:
		return 4
	if ray.is_colliding() and ray.get_collider()!=housing:
		distance = minf(distance,ray.global_position.distance_to(ray.get_collision_point())+.015)
	var end: Vector3 = start-inverse_basis_z(ray)*distance
	var which := -1
	for i in ACTIONS.size():
		if counter and i!=2: continue
		var hit = AABB(point(i)-EXTENT[i],EXTENT[i]*2.).intersects_segment(start,end)
		if hit!=null and start.distance_to(hit)<distance:
			which = i
			distance = start.distance_to(hit)
	if which<0 and seat and seat.sitting: return 4
	return which

func inverse_basis_z(node: Node3D) -> Vector3:
	return global_basis.inverse()*node.global_basis.z

func animate(dt: float, supplied: bool, nearby: bool):
	if target[2] and float(nearby)!=progress[2]: dirty = true
	if power!=supplied:
		power = supplied
		dirty = true
	if not dirty: return
	dirty = false
	for i in ACTIONS.size():
		var goal := float(target[i] and (i!=2 or nearby))
		if progress[i]==goal: continue
		progress[i] = move_toward(progress[i],goal,dt/TIMES[i])
		if progress[i]!=goal: dirty = true
		elif contact.is_valid(): contact.call(i)
	var t := smoothstep(0.,1.,progress[2])
	var rest := Vector3.ZERO if counter else Vector3(-.232,.858,.023)
	prop.position = rest+Vector3(.09*t,.358*t,.261*t)
	prop.rotation = Vector3(.39*t,-.21+2.38*t,0)
	if counter: return
	skin.set_shader_parameter("lift",t)
	# The slide travels inside the stand-off of the capsule. It is never a pusher.
	shutter.rotation.y = -1.68*smoothstep(0.,1.,progress[3])
	slide.position.z = .318*smoothstep(0.,1.,progress[0])
	var energy := smoothstep(0.,1.,progress[1]) if power else 0.
	level = move_toward(level,energy,dt*7.)
	if level!=energy: dirty = true
	bulb.visible = level>0. and not far
	bulb.light_energy = level*(.64 if area==3 else .93)
	skin.set_shader_parameter("light_level",level*1.45)
	fittings.update(far,level)
