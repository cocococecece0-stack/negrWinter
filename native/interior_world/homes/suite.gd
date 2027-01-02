extends Node3D
## A residence is a streaming peer of Fixture. It owns no clock, actor or ledger.
const A=preload("addresses.gd")
const Rooms=preload("rooms.gd")
const Light=preload("finishes.gd")
const Bath=preload("washroom.gd")
const Stock=preload("../stockroom.gd")
const EXIT=Rooms.EXIT+Vector3(0,1.37,-.09)
var LAMP:=Vector3(3.15,1.56,3.92)
const ACTIONS=["exit","reading","partition","tap","bath_light","seat","bay_light","shower","worktop","shade","sofa","storage","kitchen_tap"]
var id:String
var area:int
var counter:=false
var stock:=Stock.new()
var contact:Callable
var world
var shell:MeshInstance3D
var solids:=StaticBody3D.new()
var windows:Array[ShaderMaterial]=[]
var door:AnimatableBody3D
var bath:OmniLight3D
var lounge:OmniLight3D
var bay_light:OmniLight3D
var running:MeshInstance3D
var mirror:ShaderMaterial
var screen:ShaderMaterial
var strip:MeshInstance3D
var lever:MeshInstance3D
var spray:MeshInstance3D
var film:MeshInstance3D
var flow:ShaderMaterial
var rain_finish:ShaderMaterial
var tray:=0.
var damp:=0.
var spray_on:=-1.
var slide:=0.
var opening:=0.
var fog:=0.
var prefix:String
var wet:=-1.
var mounted:=0
var air:Node
var mains:=true
var finish:ShaderMaterial
var sofa:StaticBody3D
var kitchen_handle:Vector3
var kitchen_jet:MeshInstance3D
var work_point:=Vector3.ZERO
var task_light:OmniLight3D
var blind:MeshInstance3D
var cord:Vector3
var sky_fill:OmniLight3D
var sky_base:=.76
var bounce:=.76
var circuit:=-1
var extension:=0.

func build(data:Dictionary,persistence,_far:bool):
	id=data.home
	name="Residence_"+id
	area=A.city(id)
	prefix="interior_v1/home/"+id+"/"
	world=persistence
	global_transform=data.pose
	air=world.get_parent().get_node("Climate")
	add_child(solids)
	finish=Light.bind(area,id=="depot")
	Rooms.build(self)
	shell.material_override=finish
	add_child(stock)
	stock.install(data,world,false)
	if kitchen_jet:
		if world.states.has(prefix+ACTIONS[12]): register(12)
		kitchen_jet.visible=on(12)
	for idx in [8,9]:
		if idx==8 and work_point==Vector3.ZERO: continue
		if world.states.has(prefix+ACTIONS[idx]): register(idx)
	lounge.visible=not on(1)
	Light.sync(self,0.)
	if bay_light and world.states.has(prefix+ACTIONS[6]): register(6)
	for index in range(1,5):
		if index>1 and not door: continue
		if world.states.has(prefix+ACTIONS[index]): register(index)
	if door:
		slide=float(on(2))
		door.position=leaf_at(slide)
		if world.states.has(prefix+ACTIONS[7]): register(7)
		bath.visible=on(4)
		mirror.set_shader_parameter("slide",slide)
		Bath.update(self,0.)

func solid(at:Vector3,size:Vector3,parent:Node3D=solids):
	var shape:=CollisionShape3D.new()
	shape.position=at
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	parent.add_child(shape)

func fixed(m,at:Vector3,size:Vector3,dye:Color,kind:int):
	m.box(at,size,dye,kind)
	solid(at,size)

func light(at:Vector3,radius:float,energy:float,color:Color)->OmniLight3D:
	var bulb:=OmniLight3D.new()
	bulb.position=at
	bulb.omni_range=radius
	bulb.light_color=color
	bulb.light_energy=energy
	bulb.shadow_enabled=false
	add_child(bulb)
	return bulb

func pane(at:Vector3,size:Vector2,yaw:float,frost:float)->ShaderMaterial:
	var quad:=QuadMesh.new()
	quad.size=size
	var mat:=ShaderMaterial.new()
	mat.shader=preload("pane.gdshader")
	mat.set_shader_parameter("frost",frost)
	mat.set_shader_parameter("size_m",size)
	quad.material=mat
	var face=Rooms.M.place(self,quad,"Glazing",0.)
	face.position=at
	face.rotation.y=yaw
	return mat

func register(index:int):
	var key:String=prefix+ACTIONS[index]
	if not world.objects.has(key):
		var anchor:=Node3D.new()
		anchor.position=point(index)
		anchor.name=ACTIONS[index]
		add_child(anchor)
		world.register_object(key,anchor,1.)

func _exit_tree():
	if is_instance_valid(world):
		for key in ACTIONS: world.objects.erase(prefix+key)

func history(i:int)->String:
	# Seating lasts only until the player stands. Never register either seat.
	if i==11: return stock.id
	return prefix+ACTIONS[i] if i>0 and i<ACTIONS.size() and i not in [5,10] else ""

func on(i:int)->bool:
	return world.states.get(prefix+ACTIONS[i],{}).get("active",false)==true

func activate(i:int,rewind:bool):
	if i==11: return stock.use(rewind)
	var key:String=prefix+ACTIONS[i]
	if rewind: return world.rewind_object(key)
	register(i)
	var state:Dictionary=world.states[key].duplicate()
	state.active=not on(i)
	return world.set_object_state(key,state)

func point(i:int)->Vector3:
	match i:
		0: return EXIT
		1: return LAMP
		2: return door.position+Vector3(0,.037,.567)
		3: return Bath.MIXER
		4: return Bath.SWITCH
		12: return kitchen_handle
		11: return stock.front.transform*stock.handle
		10: return sofa.position+Vector3.UP*.422
		8: return work_point
		9: return cord
		7: return Bath.SHOWER
		6: return Vector3(3.90,1.11,-.469)
		_: return stock.extra.position

func prompt(i:int)->String:
	match i:
		0: return "Выйти на лестничную площадку"
		1: return "Зажечь торшер" if on(i) else "Погасить торшер"
		2: return "Закрыть дверь ванной" if on(i) else "Открыть ванную"
		3: return "Закрыть кран" if on(i) else "Пустить тёплую воду"
		12: return "Закрыть кран на кухне" if on(i) else "Пустить воду в мойку"
		11: return stock.prompt()
		10: return "Встать" if sofa.sitting else "Присесть отдохнуть"
		9: return "Поднять штору" if on(i) else "Опустить штору"
		8:
			match id:
				"attic": return "Погасить лампу над Якорями" if on(i) else "Осветить Стену Якорей"
				"cell": return "Задуть свечи" if on(i) else "Зажечь свечи"
				"depot": return "Погасить свет над верстаком" if on(i) else "Осветить верстак"
				"workshop","canal": return "Погасить лампу у проигрывателя" if on(i) else "Зажечь лампу у проигрывателя"
			return "Погасить подсветку" if on(i) else "Включить подсветку"
		7: return "Выключить душ" if on(i) else "Включить душ"
		6: return "Включить свет над фургоном" if on(i) else "Погасить свет над фургоном"
		4: return "Погасить свет в ванной" if on(i) else "Включить свет в ванной"
		_: return "Встать" if stock.extra.sitting else "Сесть у окна"

func aim(player)->int:
	if sofa.sitting: return 10
	if stock.seating(player): return 5
	if player.global_position.distance_squared_to(sofa.global_position)<3.90:
		player.ray.force_raycast_update()
		if player.ray.get_collider()==sofa: return 10
	if stock.aim(player): return 11
	if bay_light and A.aimed(player,to_global(point(6)),.18): return 6
	for i in range(5 if door else 2):
		var target:=to_global(point(i))
		if i==1: target+=target.direction_to(player.ray.global_position)*.14
		if i==2: target+=global_basis.x*signf(to_local(player.global_position).x-Bath.DOOR.x)*.062
		if A.aimed(player,target,[.43,.28,.27,.215,.14][i]): return i
		# Seen edge-on from inside the opening, the leaf itself hides the
		# brass pull. Allow that edge, never another collider or the jamb.
		if i==2 and player.ray.get_collider()==door:
			var hit:Vector3=player.ray.get_collision_point()
			if hit.distance_squared_to(target)<.054 and hit.distance_squared_to(player.ray.global_position)<6.15: return i
	if door and A.aimed(player,to_global(Bath.SHOWER),.16,1.95): return 7
	if kitchen_jet and A.aimed(player,to_global(kitchen_handle),.151,2.03): return 12
	if work_point!=Vector3.ZERO and A.aimed(player,to_global(work_point),.154,2.08): return 8
	if A.aimed(player,to_global(cord),.138,1.98): return 9
	return -1

func contains(at:Vector3)->bool:
	var q:=to_local(at)
	return q.x>=-2.6 and q.x<=7.6 and q.z>=-.75 and q.z<=7.45 and q.y>-.05 and q.y<3.36

func leaf_at(value:float)->Vector3:
	return Bath.DOOR-Vector3.BACK*1.10*smoothstep(0.,1.,value)

func tick(player,dt:float,supplied:bool):
	if mains!=supplied:
		mains=supplied
		for node in get_children():
			if node is OmniLight3D and node!=sky_fill: node.visible=mains
	lounge.visible=supplied and not on(1)
	if bay_light: bay_light.visible=supplied and not on(6)
	if door:
		bath.visible=supplied and on(4)
		if slide!=float(on(2)):
			var next:=move_toward(slide,float(on(2)),dt/.68)
			var proposed:=leaf_at(next)
			var d:Vector3=(to_local(player.global_position)-proposed).abs()
			if absf(d.x)>.448 or absf(d.z)>1.085:
				slide=next
				door.position=proposed
				mirror.set_shader_parameter("slide",smoothstep(0.,1.,slide))
		Bath.update(self,dt)
	var rain:=snappedf(air.rainfall,.04)
	if wet!=rain:
		wet=rain
		for pane_material in windows: pane_material.set_shader_parameter("wet",rain)
	if kitchen_jet: kitchen_jet.visible=on(12)
	stock.tick(player,dt,supplied)
	Light.sync(self,dt)
	project_family()

func project_family():
	var kitchen=get_node_or_null("KitchenMemories")
	if not kitchen: return
	if id=="attic" and is_instance_valid(kitchen.attic_corner):
		kitchen.attic_corner.position=Vector3(7.426,1.95,2.29)-kitchen.position
		preload("night_rooms.gd").archive(kitchen.attic_corner,finish)
	if area==0 and kitchen.art.visible and kitchen.art.get_meta("fridge",false)!=true:
		# Move the child's actual postcard; never manufacture an event or a second copy.
		kitchen.art.position=Vector3(.754,1.49,6.366)-kitchen.position
		kitchen.art.rotation=Vector3(0,PI,.058)
		kitchen.art.scale=Vector3.ONE*2.45
		kitchen.art.get_child(0).hide()
		kitchen.art.set_meta("fridge",true)
	if id=="canal" and is_instance_valid(kitchen.kitten) and mounted!=kitchen.kitten.get_instance_id():
		mounted=kitchen.kitten.get_instance_id()
		kitchen.base=Vector3(2.93,1.005,-.382)-kitchen.position
		kitchen.kitten.position=kitchen.base
