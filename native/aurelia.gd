extends Node3D
## Local metres relative to the Aurelia station. Loaded only during visits.
const HUB := Vector3(8000,0,0)
const LIFT := Vector3(0,.82,-94)
const DECK := Vector3(0,48.92,-94)
const ARCHIVE := Vector3(100,48.92,-100)
const TONES := [Color("598498"),Color("ad8060"),Color("53766c"),Color("746e89")]
const NAMES := ["Биржа", "Медный квартал", "Сады Эстакады", "Стеклянный мыс"]
const STEEL := Color("304655")
const GOLD := Color("dca261")
const STONE := Color("c3b9a7")
const LIGHT := Color("82ece2")
var art := preload("res://native/aurelia_art/district.gd").new()
const Skyline = preload("res://native/aurelia_skyline.gd")
var fittings := preload("res://native/aurelia_fittings.gd").new()
var attire := {}
var daytime := false
var headlamp: StandardMaterial3D
var skyline := Skyline.new()
var previous_far := 235.
var city
var stage := 0
var ending := ""
var ride := 0.0
var direction := 0
var train: Node3D
var clock := 0.0
var pulse := 0.0
var marker: MeshInstance3D
var platform: Node3D
var traffic: Node3D
var actors: Array[Node3D] = []
const Flow = preload("res://native/aurelia_flow.gd")
const Walker = preload("res://native/aurelia_walker.gd")
var flow: Flow
var contact := {}
var beams := {}
var active_room: Venue
var beam_limit := 2
var axles := {}
var tails := {}
var walkers := {}
var tunes := {}
var venue_meshes := {}
var floors: Array[ShaderMaterial] = []
var fountain_spray: ParticleProcessMaterial
var fountain_drop: SphereMesh
var pose_frame := 0
const Venue = preload("res://native/aurelia_venue.gd")
const Gallery = preload("res://native/aurelia_gallery.gd")
var street := preload("res://native/aurelia_street.gd").new()
var rain_grid := Vector2i(-999,-999)
var rain_material := ShaderMaterial.new()
var roofs := PackedVector4Array()
var cars := {}
var proxies := {}
const CAR_RANGE := 54.0



static func zone(local: Vector3) -> int:
	return int(local.x >= 200) + 2 * int(local.z >= 200)

static func decorate(key: Vector2i, road: Array, buildings: Array, body, manager, rng: RandomNumberGenerator):
	var local: Vector3 = body.position - HUB
	var area := zone(local)
	manager.chapter.art.watch(body,manager)
	for sx in [-1,1]:
		for sz in [-1,1]:
			var base := Vector3(sx*29,0,sz*29)
			var dims := Skyline.lot(key,area,sx,sz,rng)
			var color: Color = TONES[area].lightened(dims.w)
			var height := dims.z
			var w := dims.x
			var d := dims.y
			if area!=2 or sx!=sz:
				manager.chapter.skyline.dress(body,key,base,area,dims,road,buildings)
			# Each stop has one publicly accessible podium southwest of the junction.
			if sx==-1 and sz==1 and local==PLAZAS[area]:
				_roof(body,base,w,d)
				var podium := Vector3(w,height-5.,d)
				var top := base+Vector3.UP*(height*.5+2.41)
				buildings.append([top,podium,color])
				manager._solid(body,top,podium)
				var venue := Venue.new()
				venue.name = "Venue"
				body.add_child(venue)
				venue.position = base
				venue.setup(manager,area,w,d)
				_opening(body,base,w,venue.front,venue.back)
				continue
			# Low courtyards interrupt the skyline, with walkable pergolas.
			if area == 2 and sx == sz:
				for j in 5:
					for side in [-1,1]:
						road.append([base+Vector3(j*4-8,2,side*4),Vector3(.25,4,.25),GOLD,3])
					road.append([base+Vector3(j*4-8,4,0),Vector3(.42,.22,9),GOLD,3])
				for side in [-1,1]:
					var planter := base+Vector3(0,.4,side*6)
					road.append([planter,Vector3(18,1,2),STONE,4])
					road.append([planter+Vector3.UP*.85,Vector3(17,.86,1.8),Color("456955"),0])
					manager._solid(body,planter,Vector3(18,1,2))
				continue
			# Public indoor galleries occupy selected podiums, with an open entrance.
			if sx == 1 and sz == (-1 if area == 2 else 1) and posmod(key.x+key.y,3)==0:
				_roof(body,base,w,d)
				_gallery(body,manager,road,buildings,base,w,d,height,color,area)
				continue
			# Open ground-floor arcade: upper mass supported by columns.
			var arcade: bool = area == 1 or (area == 0 and sx == sz)
			if arcade:
				_roof(body,base,w,d)
				var upper := Vector3(w,height-5.0,d)
				var upper_pos := base+Vector3.UP*(height*.5+2.41)
				buildings.append([upper_pos,upper,color])
				manager._solid(body,upper_pos,upper)
				for ax in [-1,1]:
					for az in [-1,1]:
						var pillar := base+Vector3(ax*(w*.5-1),2.45,az*(d*.5-1))
						road.append([pillar,Vector3(.85,5,.85),STONE,4])
						road.append([pillar-Vector3.UP*2.16,Vector3(1.03,.44,1.03),STEEL,3])
						road.append([pillar+Vector3.UP*2.17,Vector3(1.44,.35,1.44),STEEL,3])
						for h in [-1.89,1.94]:
							road.append([pillar+Vector3.UP*h,Vector3(.98,.105,.98),GOLD,3])
						manager._solid(body,pillar,Vector3(.85,5,.85))
				for j in 3:
					var bench := base+Vector3(j*4-4,.48,0)
					road.append([bench,Vector3(2.8,.25,.8),GOLD,3])
					road.append([bench-Vector3.UP*.27,Vector3(2,.3,.6),STEEL,3])
					manager._solid(body,bench,Vector3(2.8,.5,.8))
				road.append([base+Vector3.UP*.025,Vector3(w,.12,d),STONE,4])
				road.append([base+Vector3.UP*4.9,Vector3(w+1,.18,d+1),GOLD,3])
				continue
			var size := Vector3(w,height,d)
			var pos := base+Vector3.UP*(height*.5-.09)
			buildings.append([pos,size,color])
			manager._solid(body,pos,size)
			road.append([base+Vector3.UP*4.6,Vector3(w+3,.4,d+3),GOLD if area==1 else STEEL,3])
	# Street furniture and planting stay in the existing material batch.
	for side in [-1,1]:
		for z in [-36,36]:
			var p := Vector3(side*11,.38,z)
			road.append([p,Vector3(2.8,.9,2.8),STONE,4])
			road.append([p+Vector3.UP*.45,Vector3(2.86,.12,2.86),GOLD,3])
			road.append([p+Vector3.UP*.51,Vector3(2.5,.09,2.5),Color("475446"),0])
			road.append([p-Vector3.UP*.32,Vector3(2.86,.2,2.86),STEEL,3])
			manager._solid(body,p,Vector3(2.8,.9,2.8))
	manager.chapter.fittings.street(body,manager,area,local==PLAZAS[area])
	manager.chapter.street.furnish(body,manager,local == Vector3.ZERO)
	manager.chapter.street.crossing(body,road,local,manager.chapter.flow,manager)

static func _roof(body, base: Vector3, width: float, depth: float):
	var pos: Vector3 = body.position+base
	if not body.has_meta("roofs"): body.set_meta("roofs",[])
	body.get_meta("roofs").append(Vector4(pos.x,pos.z,width*.5,depth*.5))

func nearby_venue() -> Venue:
	var tile = city.tiles.get(city.center)
	return tile.get_node_or_null("Venue") as Venue if tile else null

func nearby_gallery() -> Gallery:
	var tile = city.tiles.get(city.center)
	if not tile: return null
	var gallery := tile.get_node_or_null("Gallery") as Gallery
	return gallery if gallery and gallery.in_reach(city.scene.player.position) else null

func setup(manager):
	city = manager
	position = HUB
	previous_far = city.scene.player.camera.far
	city.scene.player.camera.far = 398.
	Venue.prepare(self)
	art.setup(city)
	skyline.setup(self)
	var data = city.scene.world.progress
	daytime = data.get("aurelia_day",false)==true
	stage = clampi(int(data.get("aurelia_stage",0)),0,3)
	ending = str(data.get("aurelia_ending",""))
	if stage == 3 and ending not in ["send","rewind"]: stage = 2
	city.found_aurelia = stage > 0
	var body := StaticBody3D.new()
	add_child(body)
	var metal := []
	var glass := []
	for x in [0,100]:
		var pos := Vector3(x,23.8,-106)
		glass.append([pos,Vector3(16,48,16),Color("385969")])
		city._solid(body,pos,Vector3(16,48,16))
		var roof := Vector3(x,47.9,-103)
		metal.append([roof,Vector3(18,.2,24),STONE,4])
		city._solid(body,roof,Vector3(18,.2,24))
		for side in [-1,1]:
			metal.append([Vector3(x+side*7.9,24,-97.9),Vector3(.46,48,.45),GOLD,3])
			for z in [-91,-115]:
				_rail(body,metal,Vector3(x,48.7,z),Vector3(18,1.4,.16))
			for z in [-110,-94]:
				_rail(body,metal,Vector3(x+side*8.9,48.7,z),Vector3(.18,1.4,8))
		_rail(body,metal,Vector3(x+(-8.9 if x==0 else 8.9),48.7,-102),Vector3(.18,1.4,9))
	# Enclosed crossing at 48 metres above the boulevard.
	var bridge := Vector3(50,47.8,-103)
	metal.append([bridge,Vector3(82,.4,6),STEEL,3])
	city._solid(body,bridge,Vector3(82,.4,6))
	for side in [-1,1]:
		_rail(body,metal,Vector3(50,48.75,-103+side*3),Vector3(82,1.5,.2))
		metal.append([Vector3(50,48.02,-103+side*2.6),Vector3(82,.02,.10),LIGHT,0])
		for j in 11:
			metal.append([Vector3(10+j*8,50,-103+side*3),Vector3(.23,4,.23),GOLD,3])
	for j in 11:
		metal.append([Vector3(10+j*8,52,-103),Vector3(.23,.24,6.3),GOLD,3])
	for side in [-1,1]:
		metal.append([Vector3(side*2,24,-96.7),Vector3(.32,48,.45),GOLD,3])
	metal.append([Vector3(100,48.7,-102),Vector3(2,1.4,.6),STEEL,3])
	metal.append([Vector3(100,49.2,-101.67),Vector3(1.7,.6,.06),LIGHT,0])
	art.watch(body,city)
	city._batch(body,metal,city.basic)
	city._batch(body,glass,city.tower_material)
	_sign("A U R E L I A    /    22 : 37",Vector3(0,6,-97.6))
	_sign("АРХИВ",Vector3(100,50.2,-102))
	platform = Node3D.new()
	add_child(platform)
	platform.position = LIFT-Vector3.UP*.9
	city._batch(platform,[[Vector3.ZERO,Vector3(4,.1,4),GOLD,3],[Vector3(0,.06,0),Vector3(3.5,.04,3.5),STEEL,3]],city.basic)
	_build_line()
	_build_life()
	_build_rain()
	set_rain(city.scene.world.progress.get("aurelia_rain",false)==true,false)
	for pos in [Vector3(0,4,-94),Vector3(0,51,-94),Vector3(100,51,-100),Vector3(-11,3,26)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffbe74")
		lamp.position = pos
		lamp.omni_range = 12
		lamp.light_energy = 3.2
		lamp.shadow_enabled = false
		add_child(lamp)
	marker = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = .02
	mesh.bottom_radius = .36
	mesh.height = 1.3
	marker.mesh = mesh
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = LIGHT
	glow.emission_energy_multiplier = 2.1
	marker.material_override = glow
	add_child(marker)

func _rail(body,items: Array,p: Vector3,size: Vector3):
	city._solid(body,p,size)
	items.append([p+Vector3.UP*.59,Vector3(size.x,.14,size.z),GOLD,3])
	items.append([p-Vector3.UP*.48,Vector3(size.x,.45,size.z),STEEL,3])

func _sign(caption: String,p: Vector3):
	var label := Label3D.new()
	label.text = caption
	label.position = p
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = .012
	label.font_size = 56
	label.modulate = LIGHT
	label.visibility_range_end = 110
	add_child(label)

func _build_line():
	var track := []
	for x in [-3,3]:
		track.append([Vector3(-10+x,8,0),Vector3(.4,.7,470),STEEL,3])
	for i in 23:
		track.append([Vector3(-10,4,i*20-220),Vector3(.85,8,1.1),STONE,4])
		track.append([Vector3(-10,7.6,i*20-220),Vector3(7,.5,1.1),STEEL,3])
	city._batch(self,track,city.basic)
	train = Node3D.new()
	add_child(train)
	var cars := []
	for car in 4:
		var z := car*12.0
		cars.append([Vector3(0,0,z),Vector3(4,3.2,11.6),STONE,3])
		for side in [-1,1]:
			cars.append([Vector3(side*2.03,-.7,z),Vector3(.09,.23,11.6),GOLD,3])
			for i in 5:
				cars.append([Vector3(side*2.05,.36,z+i*2.1-4.2),Vector3(.1,1.15,1.77),STEEL,3])
	city._batch(train,cars,city.basic)

func _save():
	city.scene.world.progress["aurelia_stage"] = stage
	city.scene.world.progress["aurelia_ending"] = ending
	city.scene.world.save_world()

func unlock():
	stage = 1
	_save()

func at(p: Vector3) -> bool:
	return (city.scene.player.position-HUB).distance_to(p)<2.8

func use(rewind: bool) -> bool:
	if direction != 0: return false
	if not rewind:
		var venue := nearby_venue()
		if venue and venue.use(city.scene.player.global_position): return true
		var gallery := nearby_gallery()
		if gallery:
			gallery.cycle(city.scene.world)
			return true
	if not rewind and stage >= 1 and (at(LIFT) or at(DECK)):
		direction = 1 if at(LIFT) else -1
		ride = 0
		city.scene.player.set_physics_process(false)
		city.scene.player.velocity = Vector3.ZERO
		return true
	if stage == 2 and at(ARCHIVE):
		ending = "rewind" if rewind else "send"
		stage = 3
		pulse = 4.0
		for mat in [city.tower_material,city.masonry,art.wall]:
			mat.set_shader_parameter("reverse_echo",rewind)
		_save()
		return true
	return false

# Use the active view, including photo mode. Never hide the building shell,
# gameplay nodes or shadow casters when the camera looks into a closed room.
func _process(_dt: float):
	if city and city.aurelia:
		skyline.stream(city.center)
		skyline.update_view(get_viewport().get_camera_3d(),city.tiles)

func _physics_process(dt: float):
	if not city.aurelia or city.scene.transit.opened: return
	clock += -dt if pulse > 0 and ending=="rewind" else dt
	_update_life(dt)
	if raining:
		rain.position = city.scene.player.position-HUB+Vector3.UP*7.
		_update_roofs(city.scene.player.position)
	if pulse > 0:
		pulse = maxf(0.,pulse-dt)
		for mat in [city.tower_material,city.masonry,art.wall]:
			mat.set_shader_parameter("echo_radius", (4.0-pulse)*56.0 if pulse>0 else -1.)
	train.position = Vector3(-10,10.1,fposmod(clock*17.,520.)-280.)
	marker.visible = stage > 0 and direction == 0 and (stage < 3 or city.scene.player.position.y > 30)
	marker.position = goal()+Vector3.UP*(1.6+.22*sin(clock*2.5))
	if direction == 0: return
	ride = minf(1,ride+dt/4.)
	var t := smoothstep(0.,1.,ride)
	var pos := LIFT.lerp(DECK,t if direction==1 else 1.-t)
	city.scene.player.position = HUB+pos
	platform.position = pos-Vector3.UP*.94
	if ride >= 1.:
		if direction == 1 and stage == 1:
			stage = 2
			_save()
		direction = 0
		city.scene.player.set_physics_process(true)

func goal() -> Vector3:
	if stage == 0: return city.relay(8)-HUB
	var p: Vector3 = city.scene.player.position-HUB
	if p.y < 30:
		if p.x < -7 and absf(p.z-26)<3: return Vector3(0,1,26)
		return LIFT
	if stage == 3 and p.x > 8: return Vector3(5,49,-103)
	if stage == 3: return DECK
	if city.scene.player.position.x-HUB.x < 8: return Vector3(6,49,-103)
	return ARCHIVE

func status() -> String:
	var p: Vector3 = city.scene.player.position-HUB
	var title := "Аурелия · "+str(NAMES[zone(p)])
	if direction != 0: return title+"\nПанорамный лифт · %d м" % roundi(p.y)
	var mobile: bool = city.scene.get_node("TouchControls").enabled
	var key := "Действие" if mobile else "E"
	var venue := nearby_venue()
	if venue:
		var prompt := venue.prompt(city.scene.player.global_position,key)
		if not prompt.is_empty(): return prompt
	var gallery := nearby_gallery()
	if gallery:
		return "Макет · %s\n%s · Следующий район" % [NAMES[gallery.exhibit],key]
	if stage==2 and at(ARCHIVE):
		return "Лика: «Если слышишь меня, решай сам»\n%s · Передать   /   %s · Отмотать" % [key,"Откат" if mobile else "R"]
	if stage>=1 and at(LIFT): return title+"\n%s · Подняться на крышу" % key
	if stage==3 and at(DECK): return title+"\n%s · Спуститься" % key
	if stage==3:
		if pulse>0: return "Сигнал возвращается к Лике" if ending=="rewind" else "Передача идёт · Башни принимают сигнал"
		if p.y>30: return title+"\nАрхив закрыт · Вернись по мосту к лифту"
		return title+("\nЭфир открыт. Голос Лики слышит весь город." if ending=="send" else "\nПетля сброшена. Запись осталась у Лики.")
	var offset := goal()-p
	var local: Vector3 = city.scene.player.global_basis.inverse()*offset
	var arrow := "↑" if -local.z > absf(local.x) else ("↓" if local.z > absf(local.x) else ("←" if local.x < 0 else "→"))
	var action := "Ретранслятор" if stage==0 else ("Лифт башни" if p.y<30 else "Переход к архиву")
	return title+"\n%s  %s · %d м" % [arrow,action,offset.length()]

const PLAZAS := [Vector3.ZERO,Vector3(400,0,0),Vector3(0,0,400),Vector3(400,0,400)]
const STOPS := [Vector3(0,1,43),PLAZAS[1]+Vector3.UP,PLAZAS[2]+Vector3.UP,PLAZAS[3]+Vector3.UP]
var night := false
var raining := false
var rain: GPUParticles3D

func visit(i: int):
	if direction != 0 or i < 0 or i>=4: return
	var p: Vector3 = HUB+STOPS[i]
	if i==0 and stage==2: p = HUB+DECK
	city.stream(p)
	city.scene.player.position = p
	city.scene.player.velocity = Vector3.ZERO
	city.scene.player.rotation = Vector3.ZERO
	city.scene.player.camera.rotation = Vector3.ZERO
	if i==0: city.scene.player.look_at(HUB+goal(),Vector3.UP)

func cycle_time():
	# Sunset -> night -> day -> sunset. F6 retains its original toggle.
	var next_night := not daytime and not night
	daytime = night
	lighting(next_night)

func lighting(dark: bool, persist := true):
	if dark: daytime = false
	night = dark
	skyline.distance_material.set_shader_parameter("night",dark)
	var env: Environment = city.scene.weather_environment.environment
	var sun: DirectionalLight3D = city.scene.weather_sun
	sun.light_color = Color("9ab8ec") if night else Color("ffdaac")
	sun.light_energy = .18 if night else (1.54 if daytime else 1.95)
	env.fog_density = .0034 if night else (.0024 if daytime else .0037)
	env.fog_light_color = Color("0c152c") if night else (Color("b4cddf") if daytime else Color("e3b998"))
	env.sky.sky_material.sky_horizon_color = Color("101d3c") if night else (Color("c3d8e4") if daytime else Color("feb77e"))
	env.sky.sky_material.sky_top_color = Color("030713") if night else (Color("326699") if daytime else Color("406784"))
	env.ambient_light_color = Color("4a6389") if night else Color("95adc2")
	env.ambient_light_energy = .47 if night else .82
	for lamp in get_children():
		if lamp is OmniLight3D: lamp.visible = night
	if raining: _rain_atmosphere()
	city.Visual.atmosphere(city,0)
	if daytime:
		sun.rotation_degrees = Vector3(-54,-38,0)
		if not raining: sun.light_color = Color("fff1dd")
		env.fog_sun_scatter = .075
	art.weather(city,night,raining,daytime)
	fittings.bulb.emission_energy_multiplier = 2.8 if night else (.63 if raining else .025)
	headlamp.emission_energy_multiplier = 3.1 if night else (1.55 if raining else .34)
	if persist:
		city.scene.world.progress["aurelia_day"] = daytime
		city.scene.world.progress["aurelia_night"] = night
		city.scene.world.save_world()

func _build_life():
	traffic = Node3D.new()
	traffic.name = "StreetLife"
	add_child(traffic)
	var mobile := OS.has_feature("mobile") or OS.has_feature("ios")
	var builder := preload("res://native/morozov_parked_cars.gd").new()
	var axle := preload("res://native/morozov_parked_cars.gd").new()
	builder.bake_model(false,axle)
	headlamp = builder.light_material
	builder.glass.roughness = .112
	axle._bake()
	var tail := -1
	for surface in builder.shared_mesh.get_surface_count():
		if builder.shared_mesh.surface_get_material(surface)==builder.tail_material: tail = surface
	var shape := SphereMesh.new()
	shape.radial_segments = 10
	shape.rings = 5
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = .86
	flow = Flow.new(12 if mobile else 24)
	flow.enable_visits()
	beam_limit = 1 if mobile else 2
	var chassis := BoxShape3D.new()
	chassis.size = Vector3(1.82,1.24,4.36)
	for i in flow.state.size():
		var actor := Node3D.new()
		traffic.add_child(actor)
		actors.append(actor)
		var parts := []
		if i % 3 == 0:
			var paint: Color = [Color("294763"),Color("bb4c3e"),Color("dfded4"),Color("525754"),Color("d59736"),Color("252632"),Color("778c91"),Color("75374b")][i%8]
			var coupe := MeshInstance3D.new()
			coupe.mesh = builder.shared_mesh
			var finish := builder.paint.duplicate() as StandardMaterial3D
			finish.albedo_color = paint
			finish.clearcoat_enabled = true
			finish.clearcoat = .77
			finish.clearcoat_roughness = .18
			finish.roughness = .29
			coupe.set_surface_override_material(builder.paint_surface,finish)
			actor.add_child(coupe)
			cars[i] = coupe
			var hull := AnimatableBody3D.new()
			hull.sync_to_physics = false
			hull.collision_layer = 0
			hull.collision_mask = 0
			var collider := CollisionShape3D.new()
			collider.shape = chassis
			collider.position.y = .75
			hull.add_child(collider)
			actor.add_child(hull)
			contact[i] = hull
			var beam := SpotLight3D.new()
			beam.position = Vector3(0,.74,-2.19)
			beam.rotation.x = -.14
			beam.spot_range = 17.
			beam.spot_angle = 24.
			beam.spot_attenuation = 1.8
			beam.light_color = Color("ffeacb")
			beam.shadow_enabled = false
			beam.visible = false
			actor.add_child(beam)
			beams[i] = beam
			tails[i] = builder.tail_material.duplicate()
			coupe.set_surface_override_material(tail,tails[i])
			axles[i] = []
			for z in preload("res://native/coupe_model.gd").WHEEL_Z:
				var pair := MeshInstance3D.new()
				pair.mesh = axle.shared_mesh
				pair.position = Vector3(0,.442,z)
				coupe.add_child(pair)
				axles[i].append(pair)
			parts = [[Vector3(0,.65,0),Vector3(1.8,.65,4.2),paint,3],
				[Vector3(0,1.15,-.25),Vector3(1.55,.65,2.1),STEEL,3],
				[Vector3(0,1.49,-.25),Vector3(1.5,.12,1.9),paint,3]]
			for side in [-1,1]:
				for end in [-1,1]:
					parts.append([Vector3(side*.89,.35,end*1.35),Vector3(.32,.65,.68),Color("171c22"),0])
				parts.append([Vector3(side*.64,.68,-2.12),Vector3(.42,.18,.05),Color("fff2ce"),0])
				parts.append([Vector3(side*.64,.68,2.12),Vector3(.42,.18,.05),Color("b82d39"),0])
			city._batch(actor,parts,city.basic)
			proxies[i] = actor.get_child(-1)
		else:
			var walker := Walker.new()
			actor.add_child(walker)
			walker.setup(shape,cloth,TONES[i%4],i)
			walkers[i] = walker
			attire[i] = fittings.wardrobe(walker,i)
	builder.free()
	axle.free()

func _update_life(dt: float):
	var p: Vector3 = city.scene.player.position-HUB
	pose_frame += 1
	var district := zone(p)
	var plaza: Vector3 = PLAZAS[district]
	var tile = city.tiles.get(Vector2i(roundi((plaza.x+HUB.x)/100.),roundi(plaza.z/100.)))
	var room := tile.get_node_or_null("Venue") as Venue if tile else null
	if is_instance_valid(active_room) and active_room!=room:
		active_room.visitor_near = false
	active_room = room
	var route := flow.visit
	route.district = district
	route.origin = Vector2(plaza.x-29.,plaza.z+29.)
	route.threshold = room.front if room else -8.
	route.aperture = room.aperture if room else 1.
	var reversing := pulse>0. and ending=="rewind"
	flow.advance(dt,clock,p,raining,reversing)
	if room: room.visitor_near = route.needs_door(flow.state[Flow.Visit.SLOT].x)
	var first := -1
	var second := -1
	var nearest := 42.
	var runner_up := 42.
	for i in actors.size():
		var actor := actors[i]
		var pos := flow.positions[i]
		actor.position = Vector3(pos.x,-.085,pos.y)
		var distance := actor.position.distance_to(p)
		actor.visible = distance<94. and absf(pos.x)<990. and absf(pos.y)<990.
		if i%3==0:
			# Disable before a lane wraps or the city is left. Never shove
			# the player during the archive's four-second reverse playback.
			var solid := actor.visible and distance<28. and not reversing
			contact[i].collision_layer = 1 if solid else 0
			if (night or raining) and actor.visible and distance<runner_up:
				if distance<nearest:
					second = first
					runner_up = nearest
					first = i
					nearest = distance
				else:
					second = i
					runner_up = distance
		if not actor.visible: continue
		var heading := (0.0 if i%2==0 else PI) if i%4<2 else (PI*.5 if i%2==0 else -PI*.5)
		actor.rotation.y = flow.turns[i] if i==Flow.Visit.SLOT else heading+flow.turns[i]
		var motion := flow.state[i]
		if i%3==0:
			var close := distance < CAR_RANGE + (4. if cars[i].visible else 0.)
			cars[i].visible = close
			proxies[i].visible = not close
			if close:
				for pair in axles[i]: pair.rotation.x = -fposmod(motion.z/Flow.RADIUS,TAU)
				tails[i].emission_energy_multiplier = 4.2 if motion.w>0. else (.95 if night else .32)
		elif distance<38. or (pose_frame+i)%3==0 or motion.y==0.:
			walkers[i].pose(motion.z,motion.y)
			if distance<29.:
				var stride := .43*sin(motion.z*TAU/1.52)*clampf(motion.y/1.55,0.,1.)
				attire[i].position.y = .75*(cos(stride)-1.)
	for id in beams:
		var beam: SpotLight3D = beams[id]
		beam.visible = id==first or (beam_limit>1 and id==second)
		if beam.visible:
			beam.light_energy = (4.2 if night else 1.8)*(1.-smoothstep(30.,42.,actors[id].position.distance_to(p)))

func _update_roofs(player: Vector3):
	# Quantise the emitter centre to 10 m. A 24 m margin covers half a bin,
	# the 14 m emitter radius and wind drift. At most two rows x two columns.
	var grid := Vector2i(roundi(player.x/10.),roundi(player.z/10.))
	if grid == rain_grid: return
	rain_grid = grid
	roofs = PackedVector4Array()
	var center := Vector2i(roundi(player.x/100.),roundi(player.z/100.))
	for x in range(center.x-1,center.x+2):
		for z in range(center.y-1,center.y+2):
			var tile = city.tiles.get(Vector2i(x,z))
			if not tile or not tile.has_meta("roofs"): continue
			for roof in tile.get_meta("roofs"):
				if absf(grid.x*10.-roof.x)<roof.z+24. and absf(grid.y*10.-roof.y)<roof.w+24.:
					roofs.append(roof)
	# The nearest bus stop has a lower canopy than a podium. It never
	# consumes one of the four arcade slots or clips rain above its roof.
	var shelter: Vector3 = HUB+PLAZAS[zone(player-HUB)]+fittings.STOP
	rain_material.set_shader_parameter("shelter",Vector4(shelter.x,shelter.z,1.16,3.05))
	roofs.resize(4)
	rain_material.set_shader_parameter("roofs",roofs)

func _build_rain():
	rain = GPUParticles3D.new()
	rain.amount = 420 if city.Visual.mobile() else 900
	rain.lifetime = 1.1
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-20,-22,-20),Vector3(40,40,40))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(14,2,14)
	motion.direction = Vector3(.16,-1,.06)
	motion.spread = 4
	motion.initial_velocity_min = 12
	motion.initial_velocity_max = 18
	motion.gravity = Vector3(0,-4,0)
	rain.process_material = motion
	var streak := QuadMesh.new()
	streak.size = Vector2(.027,.213)
	rain_material.shader = preload("res://native/aurelia_rain.gdshader")
	streak.material = rain_material
	rain.draw_pass_1 = streak
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emitting = false
	add_child(rain)

func _rain_atmosphere():
	var env: Environment = city.scene.weather_environment.environment
	env.fog_density = .0064
	env.fog_light_color = Color("111e31") if night else Color("7d8c9c")
	city.scene.weather_sun.light_energy = .22 if night else .68
	env.sky.sky_material.sky_top_color = Color("111b2d") if night else Color("657687")
	env.sky.sky_material.sky_horizon_color = env.fog_light_color

func set_rain(enabled: bool, persist := true):
	raining = enabled
	rain.emitting = enabled
	rain.visible = enabled
	if enabled:
		rain.position = city.scene.player.position-HUB+Vector3.UP*7.
	city.basic.set_shader_parameter("rain_wetness",1.0 if enabled else 0.0)
	lighting(night,false)
	if persist:
		city.scene.world.progress["aurelia_rain"] = enabled
		city.scene.world.save_world()

func _exit_tree():
	art.release()
	if is_instance_valid(city):
		if is_instance_valid(city.scene) and is_instance_valid(city.scene.player):
			if is_instance_valid(city.scene.player.camera): city.scene.player.camera.far = previous_far
		city.masonry.set_shader_parameter("echo_radius",-1.)
		city.basic.set_shader_parameter("rain_wetness",0.0)

static func _opening(body: Node3D, base: Vector3, width: float, front: float, back: float):
	if not body.has_meta("openings"): body.set_meta("openings",[])
	var start := body.global_position+base+Vector3(-width*.5+.35,.2,front+.35)
	body.get_meta("openings").append(AABB(start,Vector3(width-.7,4.1,back-front-.7)))

static func _gallery(body, manager, road: Array, buildings: Array, base: Vector3, w: float, d: float, height: float, color: Color, area: int):
	var upper := Vector3(w,height-5.0,d)
	var upper_pos := base+Vector3.UP*(height*.5+2.41)
	buildings.append([upper_pos,upper,color])
	manager._solid(body,upper_pos,upper)
	var fixtures := [
		[Vector3(0,-.16,0),Vector3(w,.18,d),STONE,4],
		[Vector3(0,2.45,d*.5),Vector3(w,5,.28),color,4],
		[Vector3(w*.5,2.45,0),Vector3(.28,5,d),color,4],
		[Vector3(-w*.5,2.45,0),Vector3(.28,5,d),color,4],
		[Vector3(0,4.45,-d*.5),Vector3(w,1,.3),GOLD,3]]
	for side in [-1,1]:
		var width := (w-5.)*.5
		fixtures.append([Vector3(side*(2.5+width*.5),1.95,-d*.5),Vector3(width,4,.3),color,4])
		fixtures.append([Vector3(side*2.55,2,-d*.5),Vector3(.18,4,.4),GOLD,3])
		var counter := Vector3(side*(w*.5-2.1),.6,1)
		fixtures.append([counter,Vector3(1.6,1.2,5),STEEL,3])
		fixtures.append([counter+Vector3.UP*.65,Vector3(1.8,.14,5.2),STONE,4])
		for j in 3:
			var seat := Vector3(side*3,.48,j*2.5-2.5)
			fixtures.append([seat,Vector3(1.4,.8,.85),TONES[area],0])
			fixtures.append([seat+Vector3(0,.52,.32),Vector3(1.4,.45,.2),TONES[area],0])
	for item in fixtures:
		var p: Vector3 = base+item[0]
		road.append([p,item[1],item[2],item[3]])
		manager._solid(body,p,item[1])
	for j in 5:
		road.append([base+Vector3(0,4.82,j*2.6-5.2),Vector3(w*.7,.08,.18),LIGHT,0])
		road.append([base+Vector3(j*2-4,-.056,0),Vector3(.08,.02,d*.85),GOLD,3])
	var sign := Label3D.new()
	sign.text = ["EXCHANGE","COPPER GALLERY","WINTER GARDEN","GLASS LOUNGE"][area]
	sign.position = base+Vector3(0,4.45,-d*.5-.19)
	sign.font_size = 48
	sign.pixel_size = .009
	sign.modulate = LIGHT
	sign.visibility_range_end = 65
	body.add_child(sign)
	var gallery := Gallery.new()
	body.add_child(gallery)
	gallery.position = base
	gallery.setup(manager,area,w,d)
	_opening(body,base,w,-d*.5,d*.5)
