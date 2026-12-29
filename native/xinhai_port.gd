extends Node3D
## One streamed ferry, landing pair and public hall per waterfront cell.
const NAMES := ["Мастерская","Фонари","Обсерватория","Турбины"]
const ACTION := ["Запустить станок","Зажечь фонари","Навести антенну","Включить турбины"]
const OFF := ["Остановить станок","Погасить фонари","Остановить антенну","Остановить турбины"]
const PALETTE := [Color("ad4c33"),Color("b23447"),Color("355b91"),Color("208579")]
const BRASS := Color("e6ad55")
const DARK := Color("183342")
const IVORY := Color("ede3cb")
const Walker = preload("res://native/aurelia_walker.gd")
const PIER := 12.
const BERTH := 7.
const Passage = preload("res://native/transport/passage.gd")
const Bridge = preload("res://native/transport/gangway.gd")
const DURATION := Passage.CROSSING
var ramps: Array[Node3D] = []
var entry := Vector3.ZERO
var city
var index := 0
var bank := 1.
var powered := false
var machine := Node3D.new()
var boat := Node3D.new()
var sound := preload("res://native/transport/audio.gd").new()
var lamp := OmniLight3D.new()
var glow := StandardMaterial3D.new()
var display := Label3D.new()
var moving := false
var aboard := false
var from_side := 1.
var elapsed := 0.
var clock := 0.
var walkers: Array[Node3D] = []
var pace := [0.,0.]
var quay := preload("res://native/human_v3/quay.gd").new()
var strides := [0.,0.]
var last_error := 0.
var fixed := []
var lit := []

func setup(manager, id: int):
	city = manager
	index = id
	bank = 1. if index%2==1 else -1.
	from_side = bank
	powered = city.canal.enabled(index)
	glow.emission_enabled = true
	glow.emission = PALETTE[index].lightened(.4)
	_hall()
	_docks()
	_ferry()
	city.canal.roofs.marina.dress(self,city.canal.roofs)
	Bridge.fit(self)
	preload("res://native/transport/river.gd").ferry(self)
	_people()
	city._batch(self,fixed,city.basic)
	city._batch(self,lit,glow)
	get_child(-1).name = "InteriorLights"
	fixed.clear()
	lit.clear()
	_refresh()

func _part(p: Vector3, size: Vector3, tint: Color, solid := false):
	fixed.append([p,size,tint,3])
	if solid: city._solid(get_parent(),position+p,size)

func _sign(label: Label3D, caption: String, p: Vector3, side: float):
	label.position = p
	label.rotation.y = PI if side>0. else 0.
	label.font_size = 48
	label.pixel_size = .009
	label.outline_size = 9
	label.text = caption
	label.visibility_range_end = 52.
	add_child(label)

func _hall():
	var vendor := Walker.new()
	vendor.setup(PALETTE[index],index+3,"Dock")
	vendor.busy = true
	vendor.position = Vector3(8.,-.08,36.12*bank)
	vendor.rotation.y = 0. if bank>0. else PI
	add_child(vendor)
	var tint: Color = PALETTE[index]
	var center := Vector3(0,0,35.*bank)
	_part(center+Vector3(0,2.7,9.8*bank),Vector3(26,5.6,.4),DARK,true)
	_part(center+Vector3.UP*5.6,Vector3(26.4,.6,20.4),DARK,true)
	for side in [-1,1]:
		_part(center+Vector3(side*12.8,2.7,0),Vector3(.4,5.6,20),tint,true)
		_part(center+Vector3(side*7.5,2.7,-9.8*bank),Vector3(11,5.6,.4),tint,true)
		for j in 6:
			_part(Vector3(side*(2.3+j*2.),2.4,24.8*bank),Vector3(.17,5,.2),BRASS)
		for j in 3:
			var bench := center+Vector3(side*8.,.32,(j-1)*5.)
			if index==1:
				city._solid(get_parent(),position+bench,Vector3(4,.8,1.2))
			else:
				_part(bench,Vector3(4,.8,1.2),DARK,true)
				_part(bench+Vector3.UP*.46,Vector3(4.1,.12,1.3),IVORY)
		for z in [27.,42.]:
			_part(Vector3(side*4.6,2.55,z*bank),Vector3(.46,5.35,.46),BRASS,true)
			lit.append([Vector3(side*4.6,4.,z*bank),Vector3(.56,.55,.56),IVORY])
	_part(Vector3(0,4.7,25.*bank),Vector3(26,1.35,.62),DARK,true)
	_part(Vector3(0,4.,24.*bank),Vector3(12,.22,2.6),BRASS)
	_sign(Label3D.new(),NAMES[index],Vector3(0,4.72,24.61*bank),bank)
	_part(center+Vector3.UP*.51,Vector3(3,1.2,2.4),DARK,true)
	_part(center+Vector3.UP*1.15,Vector3(3.1,.14,2.5),BRASS)
	_sign(display,"",center+Vector3(0,.69,-1.23*bank),bank)
	display.pixel_size = .004
	add_child(machine)
	machine.position = center+Vector3.UP*2.7
	var parts := []
	match index:
		0:
			for i in 8:
				var a := TAU*i/8.
				parts.append([Vector3(cos(a),0,sin(a)),Vector3(.48,.8,.48),BRASS])
			parts.append([Vector3.ZERO,Vector3(2.2,.21,2.2),DARK])
		1:
			for i in 5:
				var pos := Vector3((i-2)*.56,.36*cos(i*PI),0)
				parts.append([pos,Vector3(.42,.82,.42),tint])
				parts.append([pos+Vector3.UP*.47,Vector3(.48,.12,.48),BRASS])
		2:
			for i in 9:
				var x := (i-4)*.3
				parts.append([Vector3(x,.45*x*x,0),Vector3(.33,.18,1.25),IVORY])
			parts.append([Vector3(0,.42,0),Vector3(.1,1.,.1),BRASS])
		3:
			for side in [-1,1]:
				parts.append([Vector3(side*.74,0,0),Vector3(1.2,.24,.32),IVORY])
				parts.append([Vector3(0,side*.74,0),Vector3(.24,1.2,.32),BRASS])
	city._batch(machine,parts,glow)
	lamp.position = center+Vector3.UP*4.45
	lamp.light_color = tint.lightened(.58)
	lamp.omni_range = 10.
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24.
	lamp.distance_fade_length = 12.
	add_child(lamp)

func _refresh():
	lamp.light_energy = 3. if powered else .65
	glow.emission_energy_multiplier = 1.3 if powered else .03
	display.text = "В РАБОТЕ" if powered else "ОЖИДАНИЕ"

func _docks():
	for side in [-1,1]:
		_part(Vector3(0,-.045,side*PIER),Vector3(4,.08,3),BRASS)
		for x in [-2.3,2.3]:
			_part(Vector3(x,1.33,side*11.),Vector3(.15,2.8,.15),DARK,true)
		_part(Vector3(0,2.9,side*11.),Vector3(5.2,.65,.35),DARK,true)
		_sign(Label3D.new(),"ПАРОМ  •  0%d" % (index+1),Vector3(0,2.9,side*11.2),-side)

func _ferry():
	add_child(boat)
	boat.position.z = from_side*BERTH
	if index==1:
		var model := preload("res://native/xinhai_lock.gd").new()
		preload("res://native/xinhai_joinery.gd").place(boat,model.launch(),"Launch",80.)
		return
	var hull := [
		[Vector3(0,-.51,0),Vector3(2.7,.6,3.1),DARK,3],
		[Vector3(0,-.16,0),Vector3(4,.14,4.55),BRASS,3],
		[Vector3(0,2.64,0),Vector3(4.1,.22,3.8),PALETTE[index],3]]
	for side in [-1,1]:
		hull.append([Vector3(side*1.6,.31,0),Vector3(.67,.8,3.25),IVORY,3])
		for end in [-1,1]:
			hull.append([Vector3(side*1.8,1.26,end*1.6),Vector3(.11,2.6,.11),BRASS,3])
			hull.append([Vector3(side*1.65,.85,end*1.8),Vector3(.28,.26,.23),IVORY,3])
	city._batch(boat,hull,city.basic)

func _people():
	for i in 2:
		var rig := Walker.new()
		add_child(rig)
		rig.setup(PALETTE[(index+i)%4],2*index+i,"Office" if i==0 else "Dock")
		rig.rotation.y = -PI*.5
		walkers.append(rig)
		strides[i] = float(index*5+i*9)

func _patrol(dt: float, p: Vector3):
	for i in 2:
		var rig := walkers[i]
		var side := bank if i==0 else -bank
		var d: float = fposmod(strides[i],64.)
		var x := -16.+d if d<32. else 48.-d
		var dir := 1. if d<32. else -1.
		var z := quay.approach(self,i,x,side*16.,dir,p,dt)
		var gap := (p.x-x)*dir
		var wait := absf(p.z-z)<.8 and p.y<2.5 and gap>0. and gap<1.1
		var remaining := 32.-fposmod(d,32.)
		var target := (0. if side>0. else PI) if quay.pause[i]>0. else -dir*PI*.5
		rig.rotation.y = rotate_toward(rig.rotation.y,target,dt*3.65)
		var turning := absf(angle_difference(rig.rotation.y,target))>.09
		var cruise := minf(1.29+.17*i+.24*rig.acting.exposure,sqrt(5.*remaining))
		pace[i] = move_toward(pace[i],0. if wait or turning or quay.pause[i]>0. else cruise,dt*3.1)
		var speed := 0. if turning or wait or quay.pause[i]>0. else float(pace[i])
		rig.position = Vector3(x,-.09,z)
		rig.visible = rig.position.distance_squared_to(p)<70.*70.
		if rig.visible: rig.pose(strides[i],speed)
		strides[i] += minf(remaining,speed*dt)
		if remaining<=speed*dt: pace[i] = 0.

func _physics_process(dt: float):
	if not city.xinhai or city.scene.transit.opened: return
	var p := to_local(city.scene.player.global_position)
	last_error = maxf(0.,last_error-dt)
	if moving: _cross(dt)
	if p.length_squared()>105.*105.:
		for rig in walkers: rig.visible = false
		return
	_patrol(dt,p)
	if powered:
		clock += dt
		if index==3: machine.rotation.z = clock*2.4
		elif index==1: machine.position.y = 2.7+.26*sin(clock*1.7)
		else: machine.rotation.y = clock*(1.2 if index==0 else .45)

func nearby(player) -> int:
	var p := to_local(player.global_position)
	if p.y>2.5 or p.y<0.: return -1
	if absf(p.x)<2. and absf(absf(p.z)-PIER)<1.8: return 0
	if absf(p.x)<2. and absf(p.z-bank*35.)<3.25: return 1
	return -1

func prompt(player) -> String:
	if last_error>0.: return "Ошибка сохранения · повтори действие"
	if aboard: return "Паром · Переправа"
	match nearby(player):
		0:
			if moving: return "Паром в пути"
			return "Переправиться" if to_local(player.global_position).z*from_side>0. else "Вызвать паром"
		1: return OFF[index] if powered else ACTION[index]
	return ""

func use(player) -> bool:
	if moving and aboard: return true
	match nearby(player):
		0:
			if moving: return true
			entry = to_local(player.global_position)
			aboard = entry.z*from_side>0.
			moving = true
			elapsed = 0.
			if aboard:
				city.canal.riding = true
				player.velocity = Vector3.ZERO
				player.set_physics_process(false)
				city.journey.start(self,"ferry",entry,index,int(from_side))
			return true
		1:
			if city.canal.toggle(city.scene.world,index):
				powered = not powered
				last_error = 0.
				_refresh()
			else: last_error = 2.
			return true
	return false

func _cross(dt: float):
	elapsed = clampf(elapsed+city.journey.delta_for(self,dt),0.,DURATION)
	var t := Passage.travel(elapsed,DURATION,Passage.CAST_OFF)
	Bridge.pose(self,elapsed)
	var last := boat.position.z
	boat.position.z = from_side*BERTH*(1.-2.*t)
	if dt>0.: sound.mechanism(boat,"bow",absf(boat.position.z-last)/dt,Passage.ramp(elapsed))
	if aboard: city.scene.player.global_position = to_global(Passage.ferry_rider(elapsed,entry,from_side,boat.position))
	if elapsed>=DURATION:
		from_side *= -1.
		moving = false
		if aboard:
			aboard = false
			city.canal.riding = false
			city.scene.player.velocity = Vector3.ZERO
			city.scene.player.set_physics_process(true)
