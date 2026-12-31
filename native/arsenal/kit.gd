extends RefCounted
## Input owner keeps five shortcut positions. No saved combat IDs or cooldown clocks.
const Port=preload("../actors/port.gd")
const ACTIONS:=["inspect","guard","lantern","rewind","catcher"]
const NAMES:=["Осмотр","Щиток","Фонарь","Откат","Ловец"]
const FINALE:=["Осмотр","Письмо","Рассвет","Вечер","Частота"]
const ENDINGS:={"dawn":0,"evening":1,"frequency":2}
const DURATIONS:=[.36,.65,.45,1.35,.72]
const CATCHER:="kit.courier.catch"
var port=Port.new()
var locker:=""
var slot:=1
var choice:=""
var guarded:=0.
var lit:=false
var recoil:=0.
var comfort:=.65
var shown:=""
var gear:Node3D
var lamp:OmniLight3D
var _input_seq:=0
var _session:=""
var confirmed:=0
signal response(kind:String,contact:Vector3,physics_tick:int,event_id:String)

static func migrate(legacy:Dictionary)->Dictionary:
	var record:=legacy.duplicate(true)
	record.erase("weapon")
	record.erase("weapon_id")
	record["kit_revision"]=1
	record["equipped"]=""
	return record

func connect_scene(g):
	_session="w4."+Crypto.new().generate_random_bytes(12).hex_encode()
	port.connect_scene(g)
	port.connect_scene.call_deferred(g)
	if not port.reset.is_connected(clear):port.reset.connect(clear)

func clear():
	slot=1
	locker=""
	choice=""
	guarded=0.
	recoil=0.
	lit=false
	if gear:gear.hide()
	if lamp:lamp.hide()

func available()->bool:
	# First-party inventory owner must confirm the exact instance. Unknown is empty.
	var record:=port.projection("item",CATCHER)
	return record.get("value",0)==1

func at_locker(g)->bool:
	return g.car.selector(g.hero.position) and g.car.cargo_action(g.hero.position)=="" and not g.flying

func labels(g)->Array:
	if g.stage==6:return FINALE
	if locker:return ["Осмотр","Щиток","Фонарь","Откат","Взять" if locker=="take" else "Вернуть"]
	return NAMES

func select(g,index:int):
	if index not in range(1,6) or g.car.occupied or g.car.swinging:return
	clear()
	g.focus.clear()
	if g.stage==6:
		slot=index
		choice={3:"dawn",4:"evening",5:"frequency"}.get(index,"")
		return
	if index==5:
		if not port.live():return
		if at_locker(g):
			if not g.car.coach.tray and not g.car.hold.open(g.car,g.hero.global_position): return
			locker="return" if available() else "take"
		elif not available():return
	slot=index

func snapshot(g)->Dictionary:
	return {"version":1,"region_id":"ATLAS","slot":slot,"label":g.names[slot-1],
		"action":choice if g.stage==6 else ACTIONS[slot-1],"equipped":shown if gear and gear.visible else "",
		"guard":guarded>0.,"lantern":lit,"assist":g.InterfaceOptions.values.assist,
		"can_lock":can_lock(g),"can_use":allowed(g),"ledger":port.live()!=null,"choices":g.stage==6}

func allowed(g)->bool:
	return g.ready_to_play and not g.entering_morozov and g.ui.menu=="" and not g.get_tree().paused and not g.car.occupied and not g.car.swinging and not g.wallwalk.active

func can_lock(g)->bool:
	return allowed(g) and not locker and slot==5 and g.stage!=6 and g.InterfaceOptions.values.assist!=0

func use(g):
	if not allowed(g) or g.cool>0.:return
	var here:Vector3=g.hero.position
	var near_clock:bool=here.distance_to(g.clockpoint)<110.
	if g.stage==6:
		if slot==2 or (choice=="frequency" and g.seals.size()<6):
			g.ui.toggle("log")
		elif near_clock and ENDINGS.has(choice):
			g.ending=ENDINGS[choice]
			if choice=="dawn":g.city.shatter(g.city.clock)
			g.advance()
			g.ui.toggle("log")
		return
	g.cool=DURATIONS[slot-1]
	if locker:
		var take:=locker=="take"
		if at_locker(g) and available()!=take:
			_input_seq+=1
			port.request("item",CATCHER,"ATLAS",_session+".locker."+str(_input_seq),1 if take else -1)
		clear()
		return
	match ACTIONS[slot-1]:
		"inspect":
			if g.stage==0 and near_clock:
				# The loose dial is a story transition, never a damage request.
				g.city.shatter(g.city.clock)
				g.xp+=65
				g.advance()
			elif g.stage==3 and here.distance_to(g.boss.position)<91. and g.focus.clear_path(g,here+Vector3.UP,g.boss.position):
				g.boss_hp=maxi(0,g.boss_hp-1)
				g.get_node("MotionV2").gesture(-2,&"reach",.55)
				if g.boss_hp==0:
					g.shots_clear()
					g.advance()
			else:g.ui.toggle("log")
		"rewind":
			for event in g.city.ruins:
				var area:AABB=event[0].get_meta("bounds")
				if area.grow(1.).has_point(here):
					g.travel(0)
					break
			g.city.restore()
			g.target_hp.clear()
			g.city.clock.rewind=true
			g.get_node("MotionV2").interrupt()
			g.burst(here+Vector3.UP,g.city.aqua)
		"lantern":lit=not lit
		"guard":
			guarded=1.25
			g.get_node("MotionV2").gesture(-2,&"reach",.72)
		"catcher":
			if not available():
				clear()
				return
			var node=target(g)
			if not node:return
			_input_seq+=1
			var key:=_session+"."+str(_input_seq)
			contact(g,node,key)

func target(g):
	var assisted=g.focus.target(g) if can_lock(g) else null
	if assisted and (g.InterfaceOptions.values.assist==2 or assisted==g.focus.locked):return assisted
	var best:=.996
	var chosen=null
	for actor in g.focus.options(g):
		var dot:float=-g.cam.global_basis.z.dot(g.cam.position.direction_to(actor.position))
		if dot>best:
			best=dot
			chosen=actor
	return chosen

func contact(g,node,key:String)->bool:
	if locker or not allowed(g) or slot!=5 or g.stage==6 or not available() or not is_instance_valid(node):return false
	if node!=g.boss and not node in g.drones:return false
	if not g.focus.eligible(g,node,true) or node!=target(g):return false
	var id:String="atlas.guardian" if node==g.boss else node.get_meta("contact_id","")
	var point:Vector3=node.position
	var ack:=port.impact(id,"ATLAS",key,point,"catch")
	if not ack.get("fresh",false):return false
	confirmed+=1
	recoil=clampf(comfort,0.,1.)
	response.emit("catch",point,Engine.get_physics_frames(),ack.event_id)
	g.get_node("MotionV2").gesture(-2,&"reach",.28)
	# Only the original arena controller resolves its own story actors.
	g.hit(node,point,100)
	return true

func tick(g,dt:float):
	guarded=maxf(0.,guarded-dt)
	recoil=move_toward(recoil,0.,dt*4.)
	if not can_lock(g) and (g.focus.locked or g.focus.candidate):g.focus.clear()
	if locker and not at_locker(g):clear()
	if g.car.hold.key:
		if not locker: g.car.hold.requested=false
		g.car.hold.advance(g.car,dt,g.hero.global_position)
	if slot==5 and not locker and g.stage!=6 and not port.live():clear()
	if slot not in [2,3,5] or g.stage==6 or g.car.occupied or g.car.swinging or g.flying or g.wallwalk.active:
		if gear:gear.hide()
		if lamp:lamp.hide()
		return
	var id:String=ACTIONS[slot-1]
	if shown!=id or not gear:
		if gear:gear.free()
		gear=preload("equipment.gd").build(id)
		g.add_child(gear)
		shown=id
		lamp=gear.get_node_or_null("Light")
	var body=g.get_node("MotionV2").body
	var rig:Skeleton3D=body.actor.rig
	if locker:
		var rest:=Vector3(.12,1.12,g.car.spec.extent.z+.17)
		if g.car.hold.key:
			var u:=smoothstep(.08,.93,g.car.hold.amount)
			rest=g.car.hold.mount+Vector3(.427,.078+.22*u,.06+.205*u)
		gear.global_transform=g.car.global_transform*Transform3D(Basis(Vector3.UP,.54+.26*sin(g.seconds*1.22)),rest)
		gear.show()
		return
	var point:=rig.find_bone("hand_r")
	if point<0:
		gear.hide()
		return
	gear.show()
	var wrist:=rig.global_transform*rig.get_bone_global_pose(point)
	gear.global_transform=wrist*Transform3D(Basis(Vector3.RIGHT,1.57+recoil*.32),Vector3(.016,.045,-.052))
	if lamp:lamp.visible=lit
