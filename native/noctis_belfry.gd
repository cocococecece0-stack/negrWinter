extends Node3D
## Coordinates are relative to the lift shaft. The west bridge meets court 1.
const KEY := "noctis_belfry"
const STONE := Color("555169")
const INK := Color("282637")
const BRASS := Color("cc9658")
const BLUE := Color("59dfef")
const ROSE := Color("ed789b")
const UP := 32.
const TRIP := 6.
const LAND := Vector3(-4,0,0)
const ARCHIVE := Vector3(0,UP,-64)
const DOME := Vector3(0,UP,64)
const BELL := Vector3(8,UP,0)
const LOCATIONS := [ARCHIVE,DOME,BELL]
const NAMES := ["Архив","Обсерватория","Колокол"]
var night
var city
var bits := 0
var failed := -1
var dial := 0
var riding := false
var high := false
var elapsed := 0.
var clock := 0.
var swing := 0.
var lift := Node3D.new()
var stacks := Node3D.new()
var inversion := 0.
var orbits := Node3D.new()
var bell := Node3D.new()
var clapper := Node3D.new()
var sample_data := PackedByteArray()
var samples := 0
var sound := AudioStreamPlayer3D.new()
var lights: Array[StandardMaterial3D] = []
var markers: Array[Label3D] = []
var ring := MeshInstance3D.new()

func setup(host):
	night = host
	city = host.city
	position = Vector3(150,0,21.5)
	var data = city.scene.world.progress.get(KEY,0)
	if data is int or data is float:
		if data>=0 and data<=15 and int(data)==data and int(data) in [0,1,2,3,7,15]:
			bits = int(data)
	if bits & 2: dial = 2
	_tower()
	_hall(-1)
	_hall(1)
	_bell()
	_roof()
	_refresh()

func _body(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	return body

func _stone(body, items: Array, p: Vector3, size: Vector3, color := STONE):
	night._block(body,items,p,size,color)

func _sign(at: Vector3, caption: String) -> Label3D:
	var label := Label3D.new()
	add_child(label)
	label.position = at
	label.text = caption
	label.font_size = 48
	label.outline_size = 9
	label.pixel_size = .005
	label.visibility_range_end = 38.
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return label

func _tower():
	var body := _body(Vector3.ZERO)
	var a := []
	_stone(body,a,Vector3(-22,-.55,0),Vector3(18,.9,5),INK)
	_stone(body,a,Vector3(0,-1.1,0),Vector3(26,2,26))
	_stone(body,a,Vector3(0,44,0),Vector3(26,1,26),INK)
	for j in 7:
		a.append([Vector3(0,46+j*2,0),Vector3(27-j*3.8,2,27-j*3.8),INK if j%2==0 else BRASS,3])
	for side in [-1,1]:
		_stone(body,a,Vector3(-22,.7,side*2.4),Vector3(18,1.6,.2),BRASS)
		# Upper landing has an actual opening for the moving car.
		_stone(body,a,Vector3(7.5*side,UP-.6,0),Vector3(11,1,26))
		_stone(body,a,Vector3(0,UP-.6,7.5*side),Vector3(4,1,11))
		_stone(body,a,Vector3(0,UP+.8,2.*side),Vector3(4,1.8,.2),BRASS)
		_stone(body,a,Vector3(0,.8,2.*side),Vector3(4,1.8,.2),BRASS)
		for edge in [-1,1]:
			_stone(body,a,Vector3(side*12.5,22,edge*7.75),Vector3(1,44,10.5),INK)
			_stone(body,a,Vector3(side*7.75,22,edge*12.5),Vector3(10.5,44,1),INK)
			for k in 7:
				a.append([Vector3(side*11.,k*6.+2.,edge*11.),Vector3(3,5.6,3),STONE,4])
			a.append([Vector3(side*1.88,16,edge*1.88),Vector3(.18,33,.18),BRASS,3])
		_stone(body,a,Vector3(0,16,side*12.5),Vector3(5,32,1),INK)
		if side>0: _stone(body,a,Vector3(12.5,22,0),Vector3(1,44,5),INK)
		else: _stone(body,a,Vector3(-12.5,25,0),Vector3(1,38,5),INK)
	_stone(body,a,Vector3(2,16,0),Vector3(.22,34,4),BRASS)
	# E operates the car from outside its shaft on either level.
	for y in [0.,UP]:
		_stone(body,a,Vector3(-2,y+.8,0),Vector3(.15,1.8,4),BRASS)
		_sign(Vector3(-2.3,y+2.6,0),"Спуск" if y>0 else "Подъём · 32 м")
	city._batch(body,a,city.basic,true)
	add_child(lift)
	var car := [[Vector3(0,-.24,0),Vector3(3.6,.28,3.6),BRASS,3],
		[Vector3(0,3.1,0),Vector3(3.6,.25,3.6),INK,4]]
	for edge in [-1,1]:
		car.append([Vector3(0,.5,1.7*edge),Vector3(3.5,1.2,.14),BRASS,3])
		for side in [-1,1]:
			car.append([Vector3(1.68*side,1.5,1.68*edge),Vector3(.16,3.2,.16),INK,3])
	city._batch(lift,car,city.basic)
	_sign(Vector3(-30,2.8,0),"Колокольня →")
	_sign(Vector3(-2,UP+2.6,-11),"Архив")
	_sign(Vector3(-2,UP+2.6,11),"Обсерватория")

func _hall(side: int):
	var origin := ARCHIVE if side<0 else DOME
	var body := _body(origin)
	var a := []
	_stone(body,a,Vector3(0,-1.1,0),Vector3(28,2,28))
	_stone(body,a,Vector3(0,-.5,-32.5*side),Vector3(5,.8,37),INK)
	_stone(body,a,Vector3(0,13,0),Vector3(29,1,29),INK)
	_stone(body,a,Vector3(0,6,13.5*side),Vector3(28,13,1),INK)
	for edge in [-1,1]:
		_stone(body,a,Vector3(2.4*edge,.78,-32.5*side),Vector3(.2,1.76,37),BRASS)
		_stone(body,a,Vector3(edge*8.25,6,-13.5*side),Vector3(11.5,13,1),INK)
		_stone(body,a,Vector3(edge*13.5,6,0),Vector3(1,13,28),STONE)
		for k in 5:
			var at := Vector3(edge*11.8,6,k*5-10)
			_stone(body,a,at,Vector3(1.,13.,1.3),INK)
			a.append([at+Vector3(-edge*.56,0,0),Vector3(.18,10,.3),BRASS,3])
			a.append([Vector3(edge*2.38,1.35,-side*(16.+8.*k)),Vector3(.36,3.,.36),BRASS,3])
			# Flanking towers descend below the upper walkways.
			var h := 26.+k*6.
			a.append([Vector3(edge*(19.+k*2.),-h*.5+6.,k*7.-14.),Vector3(6.,h,6.),INK,4])
			for tier in 4:
				var width := 7.-tier*1.6
				a.append([Vector3(edge*(19.+k*2.),7.+tier*2.,k*7.-14.),Vector3(width,2,width),STONE,4])
	_stone(body,a,Vector3(0,.48,2*side),Vector3(2,1.16,1),BRASS)
	var trim := []
	night._gate(body,a,trim,Vector3(0,0,10*side))
	for bar in trim: a.append([bar[0],bar[1],BLUE if side<0 else ROSE,3])
	city._batch(body,a,city.basic,true)
	if side<0: _library(body)
	else: _sky(body)
	_indicator(origin,side)
	_sign(origin+Vector3(0,3,side*10),"Зеркальная арка")
	_sign(origin+Vector3(0,3,-side*13),"Колокольня")

func _library(body):
	body.add_child(stacks)
	stacks.position.y = 6.
	var books := []
	for side in [-1,1]:
		for z in [-7,0,7]:
			var base := Vector3(8*side,0,z)
			for edge in [-1,1]:
				books.append([base+Vector3(0,2,2.7*edge),Vector3(1.4,4,.16),INK,4])
			for shelf in 5:
				books.append([base+Vector3(0,shelf*.85,0),Vector3(1.5,.15,5.5),BRASS,3])
				for j in 9:
					var h := .42+posmod(j+z+shelf,4)*.09
					books.append([base+Vector3(0,shelf*.85+h*.5+.06,j*.56-2.24),Vector3(1,h,.46),[STONE,ROSE,INK,BRASS][(j+shelf)%4],0])
	city._batch(stacks,books,city.basic)
	# Shelves retract to the ceiling. Separate collision follows the resting state.
	var racks := StaticBody3D.new()
	racks.name = "Racks"
	body.add_child(racks)
	for side in [-1,1]:
		for z in [-7,0,7]: city._solid(racks,Vector3(side*8,2,z),Vector3(1.5,4,5.6))

func _sky(body):
	body.add_child(orbits)
	orbits.position.y = 6.
	var stars := []
	for j in 24:
		var angle := j*TAU/24.
		var ray := Vector3(cos(angle),0,sin(angle))
		stars.append([ray*7.,Vector3(.46,.38,.46),BRASS,3])
		if j%3==0: stars.append([ray*4.+Vector3.UP*sin(angle)*2.,Vector3(.75,.75,.75),BLUE,0])
	city._batch(orbits,stars,city.basic)
	for i in 3:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 2.+i*1.55
		hoop.outer_radius = hoop.inner_radius+.16
		hoop.rings = 36
		hoop.ring_segments = 8
		var mesh := MeshInstance3D.new()
		mesh.mesh = hoop
		mesh.rotation.z = .4*i
		mesh.material_override = _metal(BRASS)
		orbits.add_child(mesh)

func _metal(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = .62
	mat.roughness = .34
	mat.emission_enabled = true
	mat.emission = tint*.18
	return mat

func _indicator(origin: Vector3, side: int):
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	lights.append(mat)
	var offset := Vector3(0,0,side*2.) if side else Vector3(2,0,0)
	city._batch(self,[[origin+offset+Vector3.UP*1.36,Vector3(.65,.58,.65),Color.WHITE]],mat)
	markers.append(_sign(origin+offset+Vector3.UP*2.32,""))

func _bell():
	add_child(bell)
	bell.position = BELL+Vector3(1.4,9,0)
	var bronze := _metal(BRASS)
	for i in 4:
		var mesh := CylinderMesh.new()
		mesh.top_radius = [.62,.94,1.18,1.54][i]
		mesh.bottom_radius = [.94,1.18,1.54,1.98][i]
		mesh.height = .82
		mesh.radial_segments = 24
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.material_override = bronze
		piece.position.y = -.41-.82*i
		bell.add_child(piece)
	bell.add_child(clapper)
	city._batch(clapper,[[Vector3(0,-2,0),Vector3(.19,4,.19),INK,3],
		[Vector3(0,-4,0),Vector3(.62,.62,.62),BRASS,3]],city.basic)
	var base := _body(BELL)
	var parts := []
	_stone(base,parts,Vector3(2,.49,0),Vector3(1.2,1.18,1.8),INK)
	for side in [-1,1]:
		_stone(base,parts,Vector3(1.4,4.45,3*side),Vector3(.58,9,.58),BRASS)
	parts.append([Vector3(1.4,9,0),Vector3(.64,.66,7.),BRASS,3])
	city._batch(base,parts,city.basic)
	_indicator(BELL,0)
	add_child(sound)
	sound.position = bell.position
	sound.max_distance = 85.
	sound.unit_size = 8.
	var wave := TorusMesh.new()
	wave.inner_radius = .98
	wave.outer_radius = 1.
	wave.rings = 48
	wave.ring_segments = 6
	ring.mesh = wave
	ring.material_override = _metal(BLUE)
	ring.position = bell.position-Vector3.UP*3.
	ring.hide()
	add_child(ring)

# Precompute the bronze impact over many physics frames during the ascent.
func _prepare_sound():
	if sound.stream or AudioServer.get_driver_name()=="Dummy": return
	if samples==0: sample_data.resize(88200*2)
	var end := mini(88200,samples+512)
	for i in range(samples,end):
		var t := i/22050.
		var v := .42*sin(TAU*176*t)*exp(-1.1*t)+.28*sin(TAU*423*t)*exp(-1.7*t)
		v += .18*sin(TAU*917*t)*exp(-3.4*t)+.1*sin(TAU*1504*t)*exp(-9.*t)
		sample_data.encode_s16(2*i,int(v*minf(1.,t*250.)*28000))
	samples = end
	if samples==88200:
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = 22050
		sample.data = sample_data
		sound.stream = sample
		sample_data = PackedByteArray()

func _strike():
	swing = 4.
	if sound.stream: sound.play()

func _exit_tree():
	sound.stop()

# Collapse through a thin plane halfway up, then unfold on the ceiling.
func _fold():
	stacks.position.y = 12.*smoothstep(0.,1.,inversion)
	var stretch := 1.-2.*inversion
	stacks.scale.y = maxf(.01,stretch) if stretch>=0. else minf(-.01,stretch)

func _refresh():
	sync_roof()
	for i in 3:
		var on := (bits & (1<<i))!=0
		lights[i].emission = BLUE if on else ROSE
		lights[i].albedo_color = lights[i].emission
		markers[i].text = ["Свод архива","Орбита %d/3" % (dial+1),"Колокол"][i]
		if on: markers[i].text += " · ✓"
	stacks.get_parent().get_node("Racks").collision_layer = 0 if bits & 1 else 1
	inversion = 1. if bits & 1 else 0.
	_fold()
	orbits.rotation.z = (dial-2)*.31

func _save(flag: int) -> bool:
	var world = city.scene.world
	var existed: bool = world.progress.has(KEY)
	var prev = world.progress.get(KEY)
	world.progress[KEY] = bits | flag
	if not world.save_world():
		if existed: world.progress[KEY] = prev
		else: world.progress.erase(KEY)
		failed = flag
		return false
	bits |= flag
	night.spill.rebuild()
	failed = -1
	return true

func _near(p: Vector3, at: Vector3) -> bool:
	var d := p-at
	return d.y>=0. and d.y<2.7 and d.x*d.x+d.z*d.z<4.

func _id(p: Vector3) -> int:
	if _near(p,WEST): return 7
	if _near(p,ROOF+Vector3(0,0,9)): return 8
	if _near(p,ROOF-Vector3(0,0,6)): return 9
	if _near(p,LAND): return 3
	if _near(p,LAND+Vector3.UP*UP): return 4
	if _near(p,ARCHIVE-Vector3(0,0,10)): return 5
	if _near(p,DOME+Vector3(0,0,10)): return 6
	for i in 3:
		if _near(p,LOCATIONS[i]): return i
	return -1

func use(player) -> bool:
	if riding: return true
	var id := _id(to_local(player.global_position))
	failed = -1
	match id:
		0:
			if (bits & 1)==0 and _save(1):
				_refresh()
				inversion = 0.
				_fold()
		1:
			if (bits & 2)==0:
				if dial==0: dial = 1
				elif _save(2): dial = 2
				_refresh()
		2:
			if (bits & 3)==3 and ((bits & 4)!=0 or _save(4)):
				_refresh()
				_strike()
		3,4:
			high = id==4
			elapsed = 0.
			riding = true
			player.velocity = Vector3.ZERO
			player.set_physics_process(false)
			lift.position.y = UP if high else 0.
		5,6:
			if (bits & 3)==3:
				player.global_position = global_position+(DOME if id==5 else ARCHIVE)+Vector3(0,1,7 if id==5 else -7)
				player.velocity = Vector3.ZERO
				player.rotation.y = 0. if id==5 else PI
				player.camera.rotation = Vector3.ZERO
		7:
			if roof_open(): _warp(player,ROOF+Vector3(0,0,5),0.)
		8: _warp(player,WEST+Vector3(0,0,4),-PI*.5)
		9:
			if roof_open() and bits==7 and _save(8): sync_roof()
		_: return false
	return true

func _physics_process(dt: float):
	if night.court!=1 or city.scene.transit.opened: return
	var player = city.scene.player
	if riding:
		_prepare_sound()
		elapsed = minf(TRIP,elapsed+dt)
		var t := smoothstep(.65,TRIP-.65,elapsed)
		lift.position.y = UP*(1.-t if high else t)
		var offset := 1.-smoothstep(0.,.65,elapsed)+smoothstep(TRIP-.65,TRIP,elapsed)
		player.global_position = lift.global_position+Vector3(-4.*offset,1,0)
		if elapsed>=TRIP:
			high = not high
			riding = false
			player.velocity = Vector3.ZERO
			player.set_physics_process(true)
			player.rotation.y = 0. if high else PI*.5
			player.camera.rotation = Vector3.ZERO
	if bits & 1 and inversion<1.:
		inversion = minf(1.,inversion+dt*.5)
		_fold()
	if bits==7 and roof_open():
		orbit_phase = fmod(orbit_phase+dt*.06,TAU)
		skyline.rotation.y = orbit_phase
		skyline.position.y = 64.+sin(orbit_phase*4.)*2.
	if player.position.y>20.:
		clock += dt
		orbits.rotation.y = clock*(.5 if bits & 2 else .12)
	if swing>0.:
		swing = maxf(0.,swing-dt)
		bell.rotation.x = sin((4.-swing)*5.)*swing*.12
		clapper.rotation.x = -bell.rotation.x*1.6
		ring.visible = swing>0.
		var radius := 2.+(4.-swing)*22.
		ring.scale = Vector3(radius,1,radius)

func status(player, key: String) -> String:
	if riding: return "Колокольня · %d м" % roundi(lift.position.y)
	var p := to_local(player.global_position)
	var id := _id(p)
	var action := key+" · "
	if id in [0,1,2] and failed==(1<<id): return "Ошибка записи · "+action+"Повторить"
	match id:
		0: return "Архив перевёрнут · Арка за пультом" if bits & 1 else action+"Перевернуть архив"
		1: return "Орбита настроена · Арка за пультом" if bits & 2 else action+"Свести кольца · %d/2" % dial
		2: return action+"Ударить в колокол" if (bits & 3)==3 else "Нужны архив и обсерватория"
		3: return action+"Подняться на 32 м"
		4: return action+"Спуститься"
		5,6:
			if (bits & 3)!=3: return "Арка спит · Настрой оба зала"
			return action+("В обсерваторию" if id==5 else "В архив")
		7: return action+"На Венец · 64 м" if roof_open() else "Закрой разлом и ударь в колокол"
		8: return action+"Назад в Звонницу"
		9:
			if failed==8: return "Ошибка записи · "+action+"Повторить"
			return "Венец неподвижен" if bits==15 else action+"Остановить вращение башен"
	if p.y>60.: return "Венец · Спуск у южного края" if bits==15 else "Венец · Пульт у северного края"
	if p.y<20.:
		var offset: Vector3 = player.global_basis.inverse()*(LAND-p)
		return "Подъёмник · %d м · Выход на западе" % roundi(offset.length())
	var target := ARCHIVE if (bits & 1)==0 else DOME if (bits & 2)==0 else BELL
	var name_text := "Архив" if (bits & 1)==0 else "Обсерватория" if (bits & 2)==0 else "Колокол"
	if bits==7 and roof_open():
		target = WEST
		name_text = "Венец"
	elif bits>=7:
		target = LAND+Vector3.UP*UP
		name_text = "Звон прозвучал · Спуск"
	# Follow the walking lanes around the shaft, through the two narrow doorways.
	var waypoint: Vector3 = target
	if absf(p.z)>65. and absf(p.x)<3.:
		waypoint = Vector3(4,UP,p.z)
	elif absf(p.z)>13. and absf(p.z-target.z)>40.:
		waypoint = Vector3(0,UP,signf(p.z)*8.)
		if absf(p.x)>2. and absf(p.z)>54.: waypoint = Vector3(4.*signf(p.x),UP,signf(p.z)*56.) if absf(p.z)>57. else Vector3(0,UP,signf(p.z)*56.)
	elif absf(p.z)>13. and absf(p.z-target.z)<40. and absf(p.z)>68.:
		waypoint = Vector3(4,UP,target.z)
	elif absf(p.z)<=13.:
		if absf(target.z)>13.:
			if absf(p.x)>2. or p.z*signf(target.z)<4.:
				var x := 4.*signf(p.x) if absf(p.z)<3. else 0.
				if absf(p.z)>=3. and p.z*target.z<0.: x = -4.
				if p.z*target.z<0. and absf(p.x)<3.: waypoint = Vector3(-4,UP,p.z)
				else: waypoint = Vector3(x,UP,signf(target.z)*7.)
		elif p.x*target.x<0. and absf(p.z)<4.:
			waypoint = Vector3(p.x,UP,5.)
		elif absf(p.z)>=4. and absf(p.x-target.x)>1.:
			waypoint = Vector3(target.x,UP,p.z)
	var d: Vector3 = player.global_basis.inverse()*(waypoint-p)
	var arrow := ("↑" if d.z<0 else "↓") if absf(d.z)>absf(d.x) else ("←" if d.x<0 else "→")
	return "%s %s · %d м" % [arrow,name_text,roundi(d.length())]

const ROOF := Vector3(0,64,0)
const WEST := Vector3(-8,UP,0)
var skyline := Node3D.new()
var roof_light := StandardMaterial3D.new()
var roof_board: Label3D
var orbit_phase := 0.

func _roof():
	var body := _body(ROOF)
	var a := []
	_stone(body,a,Vector3(0,-1,0),Vector3(26,1.8,26),STONE)
	for side in [-1,1]:
		_stone(body,a,Vector3(12.8*side,.71,0),Vector3(.4,1.62,26),BRASS)
		_stone(body,a,Vector3(0,.71,12.8*side),Vector3(26,1.62,.4),BRASS)
		for edge in [-1,1]:
			var foot := Vector3(11*edge,0,11*side)
			_stone(body,a,foot+Vector3.UP*3.,Vector3(1.,6.,1.),INK)
			for k in 4:
				var w := 2.-.45*k
				a.append([foot+Vector3.UP*(6.+k),Vector3(w,1.,w),BRASS,3])
	_stone(body,a,Vector3(0,.45,-8),Vector3(2.6,1.1,1),INK)
	city._batch(body,a,city.basic,true)
	var threshold := _body(WEST)
	var frame := []
	for side in [-1,1]:
		_stone(threshold,frame,Vector3(-1,2.4,side*2.),Vector3(.6,4.8,.6),BRASS)
	frame.append([Vector3(-1,4.8,0),Vector3(.9,.7,4.7),INK,4])
	city._batch(threshold,frame,city.basic)
	roof_board = _sign(WEST+Vector3(-1,3,0),"")
	_sign(ROOF+Vector3(0,2,9),"Спуск в Звонницу")
	roof_light.emission_enabled = true
	city._batch(self,[[WEST+Vector3(-1,4,0),Vector3(.3,.22,4),Color.WHITE],
		[ROOF+Vector3(0,1.3,-8),Vector3(2.4,.38,.8),Color.WHITE],
		[ROOF+Vector3(0,-.09,9),Vector3(4.,.05,3.),Color.WHITE]],roof_light)
	add_child(skyline)
	skyline.position = ROOF
	var district := []
	for i in 24:
		var phi := TAU*i/24.
		var axis := Vector3(sin(phi),0,cos(phi))
		var anchor := axis*(44.+(i%3)*8.)
		var h := 6.+float((7*i)%11)
		var sign_y := 1. if i%2 else -1.
		district.append([anchor+Vector3.UP*sign_y*(h*.5+4.),Vector3(5,h,5),INK,4])
		for tier in 4:
			var w := 6.-tier*1.35
			district.append([anchor+Vector3.UP*sign_y*(4.+h+tier*1.65),Vector3(w,1.7,w),STONE if tier%2 else BRASS,3])
		for floor_id in 3:
			district.append([anchor-axis*2.5+Vector3.UP*sign_y*(5.+floor_id*1.9),Vector3(1.8,.4,1.8),BLUE,0])
	city._batch(skyline,district,city.basic)

func roof_open() -> bool:
	return night.progress==4 and (bits & 7)==7

func sync_roof():
	roof_board.text = "Венец · 64 м" if roof_open() else "Закрой разлом и ударь в колокол"
	roof_light.emission = BLUE if roof_open() else ROSE
	roof_light.albedo_color = roof_light.emission
	skyline.visible = roof_open()
	if bits==15:
		skyline.rotation.y = 0.
		skyline.position.y = 64.

func _warp(player, at: Vector3, angle: float):
	player.global_position = global_position+at+Vector3.UP
	player.velocity = Vector3.ZERO
	player.rotation.y = angle
	player.camera.rotation = Vector3.ZERO
