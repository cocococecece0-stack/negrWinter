extends Node3D
## Gameplay addresses in metres. Country maps each legacy chart to world coordinates.
const Geo=preload("res://native/country/geo.gd")
var country:=preload("res://native/country/reach.gd").new()
const NAMES := ["Северный", "Старый вокзал", "Сталелитейный", "Речной порт", "Академгородок", "Телецентр", "ТЭЦ", "Аэродром", "Аурелия · Финансовый квартал","Синьхай","Ноктис"]
const Plan = preload("res://native/horizon/parcel.gd")
const CENTERS := Plan.CENTERS
const NOTES := [
	"Диспетчерская замолчала в 22:37. На ленте остался голос Лики.",
	"В журнале прибытия один и тот же поезд записан семь раз.",
	"В литейном цехе нашли жетон Лики. Металл ещё тёплый.",
	"Лёд треснул под причалом. Из глубины ответила Орра.",
	"Самописец уцелел. Каждый откат сдвигает сигнал к западу.",
	"В эфире слышно объявление рейса. В Морозове таких рейсов нет.",
	"Резервное питание держит коридор открытым до следующего прилива.",
	"На посадочном талоне Лики проступает название города. Аурелия.",
	"На табло снова 22:37. След Лики ведёт к стеклянной башне."
]
const COLORS := Plan.COLORS
const HEIGHTS := Plan.HEIGHTS
const STOPS := [Vector3(-12,0,30),Vector3(12,0,26),Vector3(-11,0,22),Vector3(11,0,36),Vector3(-11,0,32),Vector3(11,0,22),Vector3(-11,0,36),Vector3(12,0,28),Vector3(-11,0,26),Vector3(0,0,18),Vector3(0,0,12)]
const STEP := 100.0
const SEAM_MARGIN := 2.0
var tiles := {}
var approach:=preload("res://native/core/perf/approach.gd").new()
# First arrival only. Horizon displays real surveyed lots until each outer
# collision/close-detail tile replaces them. Any warp drains this queue.
var outer_arrival:Array[Vector2i]=[]
var horizon := preload("res://native/horizon/stream.gd").new()
var _last_eye := Vector3.INF
var center := Vector2i(-999,-999)
var district := 0
var signals := 0
var message := ""
var seconds := 0.0
var scene
const Visual = preload("res://native/morozov_visual_profile.gd")

func _weather_light(mode: int):
	if not aurelia: Visual.atmosphere(self,mode)

var tower_material := ShaderMaterial.new()
var masonry := ShaderMaterial.new()
var basic := ShaderMaterial.new()
enum Finish { PAINT, ROAD, SNOW, METAL, CEMENT, LAMP }
var cube := BoxMesh.new()
var fronts := preload("res://native/city_fronts.gd").new()
var pin: Node3D
const Aurelia = preload("res://native/aurelia.gd")
var chapter
var aurelia := false
const Xinhai = preload("res://native/xinhai.gd")
const Line = preload("res://native/xinhai_line.gd")
var line: Line
var canal := Xinhai.new()
var xinhai := false
const Noctis = preload("res://native/noctis.gd")
var night_city: Noctis

func noctis_open() -> bool:
	var data = scene.world.progress
	return canal_open() and data.get("xinhai_canal",0)==3 and data.get("xinhai_grid",0)==7

func canal_open() -> bool:
	var data = scene.world.progress
	return signals==255 and data.get("aurelia_stage",0)==3 and data.get("aurelia_ending","") in ["send","rewind"]

const Journey = preload("res://native/transport/journey.gd")
var journey: Journey
var bus:=preload("res://native/transport/relay_bus.gd").new()
var active := false
var found_aurelia := false
const Scan = preload("res://native/street_finish.gd")

func configure(owner_scene):
	scene = owner_scene
	journey = Journey.new()
	add_child(journey)
	var traffic:=preload("res://native/transport/service.gd").new()
	add_child(traffic)
	bus.install(self,traffic)
	add_child(bus)
	add_child(preload("res://native/living/residents.gd").new())
	tower_material.shader = preload("res://native/morozov_blocks.gdshader")
	masonry.shader = tower_material.shader
	masonry.set_shader_parameter("brick", true)
	basic.shader = preload("res://native/morozov_paving.gdshader")
	basic.set_shader_parameter("asphalt", preload("res://assets/asphalt_02_diff_1k.jpg"))
	basic.set_shader_parameter("asphalt_n", preload("res://assets/asphalt_02_nor_gl_1k.jpg"))
	basic.set_shader_parameter("asphalt_r", preload("res://assets/asphalt_02_rough_1k.jpg"))
	basic.set_shader_parameter("metal", preload("res://assets/blue_metal_plate_diff_1k.jpg"))
	basic.set_shader_parameter("metal_n", preload("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	basic.set_shader_parameter("metal_arm", preload("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	_street_surfaces(0)
	signals = int(scene.world.progress.get("relays",0)) & 255
	_ground(Vector3(1000,-.34,2000),8100)
	_ground(Aurelia.HUB-Vector3.UP*.34,2100)
	pin = Node3D.new()
	add_child(pin)
	var beacon := MeshInstance3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = .12
	pole.bottom_radius = .26
	pole.height = 1.4
	beacon.mesh = pole
	beacon.position.y = 1.12
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color("6cebd7")
	glow.emission_energy_multiplier = 2.4
	beacon.material_override = glow
	pin.add_child(beacon)
	pin.hide()
	horizon.setup(self)
	country.setup(self)
	var weather = scene.get_node("Weather")
	weather.weather_changed.connect(_weather_light)
	_weather_light(weather.mode)
	# A saved remote station is applied by the normal hub on this same
	# deferred pass. Avoid generating a winter neighbourhood just to free it.
	# On denied travel the first physics tick streams the actual player cell.
	var staged:bool=scene.has_meta("stream_arrival")
	if not staged or scene.get_meta("stream_arrival")<=0 or not scene.mission.completed:
		stream(Vector3.ZERO,staged)

func _street_surfaces(index: int) -> void:
	# Same batch and hit bodies through a transfer, different plates. Never
	# retain the tyre and footpath sets after leaving the winter districts.
	if index==8:
		Scan.bind(masonry,"wall","factory_brick")
		masonry.set_shader_parameter("plate_m",1.5)
	else:
		masonry.set_shader_parameter("wall", preload("res://assets/environment/redbrick.jpg"))
		masonry.set_shader_parameter("wall_n", preload("res://assets/environment/redbrick_normal.jpg"))
		masonry.set_shader_parameter("wall_arm", preload("res://assets/architecture/brick_wall_006_arm_1k.jpg"))
		masonry.set_shader_parameter("plate_m",3.)
	if index<8:
		Scan.bind(tower_material,"wall","concrete_slab_wall_02")
		tower_material.set_shader_parameter("plate_m",2.1023)
		Scan.bind(basic,"ruts","snow_05")
		Scan.bind(basic,"snow","snow_01")
	else:
		Scan.plaster(tower_material,"wall")
		tower_material.set_shader_parameter("plate_m",1.)
		Scan.bind(basic,"ruts","")
		basic.set_shader_parameter("snow_arm",null)
		_set_snow(index==8)
	_set_stone(index==10)
	# At configure() the three original concrete bindings are already live.
	# Only detach/restore them when crossing the winter boundary.
	if (district<8)==(index<8): return
	# Three persistent owners survive tile eviction. Change only their
	# samplers, never reapply tint/UV transforms on a round trip.
	var winter := index<8
	for mat: StandardMaterial3D in [scene.facades.concrete,scene.structure.base_material,scene.get_node("WinterStreet").materials.concrete]:
		mat.albedo_texture = tower_material.get_shader_parameter("wall") if winter else null
		mat.normal_texture = tower_material.get_shader_parameter("wall_n") if winter else null
		mat.roughness_texture = tower_material.get_shader_parameter("wall_arm") if winter else null
		mat.ao_texture = mat.roughness_texture

func _set_snow(rain: bool):
	var snow_material: StandardMaterial3D = scene.get_node("WinterStreet").materials.snow
	if rain:
		snow_material = StandardMaterial3D.new()
		preload("res://native/morozov_surface_detail.gd").apply(snow_material,"rain_breakup")
	basic.set_shader_parameter("snow",snow_material.albedo_texture)
	basic.set_shader_parameter("snow_n",snow_material.normal_texture)

func _set_stone(noctis: bool):
	# Share the campaign's scanned 2 m courses. Release them on exit instead
	# of keeping another three texture bindings in every street shader.
	basic.set_shader_parameter("cement", load("res://assets/detail/white_sandstone_bricks_diff_2k.jpg") if noctis else tower_material.get_shader_parameter("wall"))
	basic.set_shader_parameter("cement_n", load("res://assets/detail/white_sandstone_bricks_nor_gl_2k.jpg") if noctis else tower_material.get_shader_parameter("wall_n"))
	basic.set_shader_parameter("cement_arm", load("res://assets/detail/white_sandstone_bricks_arm_2k.jpg") if noctis else tower_material.get_shader_parameter("wall_arm"))

func _ground(pos: Vector3, width: float):
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	_solid(body, Vector3.ZERO, Vector3(width,.5,width))

func _solid(body: StaticBody3D, pos: Vector3, size: Vector3):
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	body.add_child(col)

func region(p: Vector3) -> int:
	if p.x > 14000: return 10
	if p.x > 10500: return 9
	if p.x > 6500: return 8
	var col := clampi(floori((p.x+3000)/2000),0,3)
	return [1,0,2,3,4,5,6,7][col + (4 if p.z >= 2000 else 0)]

func point(i: int) -> Vector3:
	var cell: Vector2i = CENTERS[i]
	return Vector3(cell.x*STEP,0,cell.y*STEP)

func relay(i: int) -> Vector3:
	return point(i) + STOPS[i]

func _batch(parent: Node3D, items: Array, mat: Material, structure := false):
	if items.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = mat == basic
	mm.mesh = cube
	mm.instance_count = items.size()
	for i in items.size():
		var item: Array = items[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(item[1]),item[0]))
		mm.set_instance_color(i,item[2])
		if mm.use_custom_data:
			var finish: int = item[3] if item.size() > 3 else Finish.METAL
			var code := Color(0,1,0,1) if finish==Finish.LAMP else Color(float(finish)*.25,0,0,1)
			mm.set_instance_custom_data(i,code)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = mm
	batch.material_override = mat
	if not structure and mat!=tower_material and mat!=masonry:
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)

func _build(key: Vector2i):
	var body:=approach.take(key)
	if body:
		tiles[key]=body
		body.process_mode=Node.PROCESS_MODE_INHERIT
		body.show()
		return
	body=StaticBody3D.new()
	add_child(body)
	tiles[key]=body
	_populate(key,body)

func _populate(key:Vector2i,body:StaticBody3D):
	body.position = Vector3(key.x*STEP,0,key.y*STEP)
	var id := region(body.position)
	if id==10: return
	if Geo.margin(Geo.xz(Geo.address(body.position,id)),Geo.chart(id))>0.:
		body.set_meta("parcels",[])
		return
	var lots:Array[Plan.Lot]=horizon.residents[key].lots if horizon.residents.has(key) else Plan.survey(key)
	body.set_meta("parcels",lots)
	if id==9:
		canal.build(self,body,lots)
		return
	var ground := []
	var buildings := []
	var asphalt := Color("39424b")
	var surface := Finish.CEMENT if id == 8 else Finish.SNOW
	var snow := Color("c7d4de") if id != 8 else Color("8f8c84")
	ground.append([Vector3(0,-.14,0),Vector3(100,.098,100),snow,surface])
	if key == Vector2i.ZERO:
		ground.append([Vector3(0,-.145,0),Vector3(10,.12,42),asphalt,Finish.ROAD])
		for stripe in 12:
			ground.append([Vector3(0,-.078,-19+stripe*3.5),Vector3(.15,.008,1.6),Color("b6b5ae"),Finish.PAINT])
		for side in [-1,1]:
			ground.append([Vector3(0,-.12,35.5*side),Vector3(14,.069,29),asphalt,Finish.ROAD])
			ground.append([Vector3(35.5*side,-.12,0),Vector3(29,.073,14),asphalt,Finish.ROAD])
	else:
		ground.append([Vector3(0,-.12,0),Vector3(14,.069,100),asphalt,Finish.ROAD])
		ground.append([Vector3(0,-.12,0),Vector3(100,.073,14),asphalt,Finish.ROAD])
	for side in [-1,1]:
		for offset in [-39,-19,19,39]:
			if key == Vector2i.ZERO and absi(offset) < 22: continue
			ground.append([Vector3(side*7.5,2.95,offset),Vector3(.14,6,.14),Color("465159")])
			ground.append([Vector3(side*6.8,5.88,offset),Vector3(1.6,.16,.38),Color("cfac73")])
			if id<8:
				ground.append([Vector3(side*6.8,5.765,offset),Vector3(1.25,.096,.3),Color("ffe1a4"),Finish.LAMP])
				ground.append([Vector3(side*7.5,.28,offset),Vector3(.29,.72,.29),Color("38414b"),Finish.METAL])
			if id==8:
				# A visible emitter under the existing arm, no extra OmniLights.
				ground.append([Vector3(side*6.64,5.765,offset),Vector3(1.14,.084,.31),Color("ffb05f"),Finish.LAMP])
				ground.append([Vector3(side*7.5,.37,offset),Vector3(.32,.95,.32),Color("344756"),Finish.METAL])
				ground.append([Vector3(side*7.5,.91,offset),Vector3(.23,.13,.23),Color("bc8252"),Finish.METAL])
		for offset in [-29,29]:
			ground.append([Vector3(side*7.12,-.045,offset),Vector3(.22,.12,41),snow,Finish.CEMENT])
	for i in 10:
		if id==8: break # Double yellow lines are part of the Aurelia curb mesh.
		var offset := i*10.0-45
		if key == Vector2i.ZERO and absf(offset)<22: continue
		if id>=8 or key!=CENTERS[id] or offset!=(35. if id==0 else 15.):
			ground.append([Vector3(0,-.077,offset),Vector3(.16,.01,4),Color("dedbd0"),Finish.PAINT])
		ground.append([Vector3(offset,-.075,0),Vector3(4,.01,.16),Color("dedbd0"),Finish.PAINT])
	if id == 8:
		Aurelia.decorate(key,ground,buildings,body,self,lots)
		if key == CENTERS[8]: _station(body,8,ground)
		_batch(body,ground,basic)
		fronts.decorate(body,buildings,id)
		_batch(body,buildings,masonry if Aurelia.zone(body.position-Aurelia.HUB)==1 else tower_material)
		return
	for lot in lots:
		var base := lot.base
		var x := signi(roundi(base.x))
		var z := signi(roundi(base.z))
		var width := lot.extent.x
		var height := lot.extent.y
		var depth := lot.extent.z
		var colour := lot.tone
		if lot.kind==Plan.Use.RUNWAY: continue
		if lot.kind==Plan.Use.CARGO:
			if key == CENTERS[id]: preload("res://native/streetside/winter.gd").dock(body,base)
			for n in 4:
				var pos := base + Vector3(n*4-6,1.45,0)
				ground.append([pos,Vector3(3,3,12),Color("985342") if n%2 else colour])
				_solid(body,pos,Vector3(3,3,12))
			continue
		var size := Vector3(width,height,depth)
		var pos := base + Vector3.UP*(height*.5-.09)
		buildings.append([pos,size,colour])
		if key == CENTERS[id] and x<0 and z>0:
			preload("res://native/streetside/winter.gd").court(body,base,depth,id)
		_solid(body,pos,size)
		ground.append([base+Vector3.UP*height,Vector3(width+.6,.32,depth+.6),snow,surface])
		if id==1: ground.append([base+Vector3.UP*(height+1),Vector3(6,2,5),colour.darkened(.25)])
		if id == 8 or id == 5:
			buildings.append([base+Vector3.UP*(height+4),Vector3(width*.67,8,depth*.72),colour])
	if key == CENTERS[id]:
		if id==0 or id==7:
			for i in 6:
				var x := 9.0+i*5
				ground.append([Vector3(x,3,10),Vector3(.34,6,.34),Color("495963")])
				ground.append([Vector3(x,6,9),Vector3(5.1,.46,5),Color("dce6e8")])
		preload("res://native/morozov_landmarks.gd").build(body,id,self)
		preload("res://native/morozov_street_kit.gd").crossing(body,ground,35. if id==0 else 15.,Finish.PAINT)
		_station(body,id,ground)
	_batch(body,ground,basic)
	fronts.decorate(body,buildings,id)
	_batch(body,buildings,masonry if id in [1,2,3,6] else tower_material)

func stream(p: Vector3,initial:=false):
	# Retain the loaded side of each seam through a short turn. The 5×5
	# neighbourhood covers both sides. Warps still resolve in one pass.
	var next := Vector2i(roundi(p.x/STEP),roundi(p.z/STEP))
	if next!=center:
		if absf(p.x-center.x*STEP)<STEP*.5+SEAM_MARGIN: next.x=center.x
		if absf(p.z-center.y*STEP)<STEP*.5+SEAM_MARGIN: next.y=center.y
	if next == center: return
	# A jump of five tiles leaves no shared cell between the two 5 × 5 grids.
	# Keep meshes shared on every walking seam, release them on long transfers.
	if maxi(absi(next.x-center.x),absi(next.y-center.y))>4:
		fronts.cache.clear()
		fronts.roofs.clear()
		fronts.winter.release()
	outer_arrival.clear()
	center = next
	_last_eye = Vector3.INF
	for key in tiles.keys():
		if maxi(absi(key.x-center.x),absi(key.y-center.y)) > 2:
			# Detach physics and signal owners before a same-frame return.
			remove_child(tiles[key])
			tiles[key].queue_free()
			tiles.erase(key)
	for x in range(-2,3):
		for y in range(-2,3):
			var key := center+Vector2i(x,y)
			if tiles.has(key):continue
			if initial and maxi(absi(x),absi(y))==2:
				outer_arrival.append(key)
			else:_build(key)
	if line:
		# Two local hops before _process can restore the centre but replace
		# edge cells. Rebind water strips to this exact set of live tiles.
		line.get_node("Surfaces").grid._collect(self)
		for yard in line.yards: yard.terminal.sync_cell()
	approach.clear(self)
	horizon.move(center)

func travel(i: int, arrival:=Vector3.INF) -> bool:
	if (country.driving() or country.rail.riding) and not country.crossing: return false
	if bus.riding and not bus.transfer: return false
	if bus.waiting: bus.waiting=false
	if canal.riding or (night_city and night_city.tower and night_city.tower.riding): return false
	if i < 0 or i > 10 or (i==10 and not noctis_open()) or (i==9 and not canal_open()) or (i == 8 and signals != 255): return false
	if not approach.ready.is_empty():approach.clear(self)
	if is_instance_valid(chapter):
		if chapter.direction != 0: return false
		# A second tap on Aurelia is a local journey. Resident tiles keep
		# the current chapter's venues, traffic, weather and signal bindings.
		if i == 8:
			chapter.visit(0)
			seconds = 0
			return true
		tower_material.set_shader_parameter("echo_radius",-1.0)
		remove_child(chapter)
		chapter.queue_free()
		chapter = null
	if is_instance_valid(night_city):
		remove_child(night_city)
		night_city.queue_free()
		night_city = null
	# Re-selecting the canal in this visit only moves the player. Keep the
	# express, its sky and station bindings unless a save/rewind changed power.
	var data: Dictionary = scene.world.progress
	var local_canal: bool = (i==9 and is_instance_valid(line)
		and line.grid==data.get(Line.KEY,0) and line.machines==data.get(Line.Yard.KEY,0))
	if is_instance_valid(line) and not local_canal:
		remove_child(line)
		line.queue_free()
		line = null
		if i!=9: canal.roofs.release()
	active = true
	country.chart(i)
	if i!=district and (i>=8 or district>=8): _street_surfaces(i)
	district = i
	aurelia = i == 8
	xinhai = i == 9
	if xinhai: canal.restore(scene.world)
	if xinhai and not local_canal:
		line = Line.new()
		line.name = "CanalExpress"
		add_child(line)
		line.position = Xinhai.HUB
		line.setup(self)
	var p := point(i)+Vector3(0,1,43)
	if aurelia:
		chapter = Aurelia.new()
		chapter.name = "Aurelia"
		add_child(chapter)
		chapter.setup(self)
		if chapter.stage == 2: p = Aurelia.HUB + Aurelia.DECK
	if arrival.is_finite(): p=arrival
	stream(p)
	scene.player.position = p
	if not arrival.is_finite():
		scene.player.velocity = Vector3.ZERO
		scene.player.rotation = Vector3.ZERO
		scene.player.look_at(relay(i)+Vector3.UP,Vector3.UP)
		if aurelia and chapter.stage > 0:
			scene.player.look_at(Aurelia.HUB+chapter.goal(),Vector3.UP)
		scene.player.camera.rotation = Vector3.ZERO
	if i==10:
		night_city = Noctis.new()
		add_child(night_city)
		night_city.setup(self,arrival.is_finite())
	scene.get_node("Snowfall").visible = not aurelia and not xinhai and i!=10
	scene.get_node("Snowfall").particles.restart()
	if not local_canal:
		scene.get_node("Weather").set_weather(1 if night_city else 0 if aurelia or xinhai else int(scene.world.progress.get("weather",0)))
	if xinhai: canal.update(self,p)
	journey.resume.call_deferred(i)
	if aurelia: chapter.lighting(scene.world.progress.get("aurelia_night",false)==true,false)
	seconds = 0
	# Settle the input context before accepting any post-arrival touches.
	# A deferred HUD refresh would otherwise clear the first new gesture.
	var pad = scene.get_node_or_null("TouchControls")
	if pad and pad.overlay and not country.crossing: pad.overlay.sync(true)
	return true

func _process(_delta: float):
	if not outer_arrival.is_empty():
		var key:Vector2i=outer_arrival.pop_back()
		if not tiles.has(key):
			_build(key)
			horizon.dirty=true
			_last_eye=Vector3.INF
		if outer_arrival.is_empty():
			# The facing sampler otherwise keeps the first 3x3 result until
			# the player moves six metres. Invalidate once on completion.
			scene.get_node("WorldDetail").facings.current_frame=-1
	elif (aurelia or xinhai) and active:
		approach.advance(self)
	# Skip distant cells outside the render range plus a diagonal margin.
	# Use the active camera (including photo mode), never a cached player pose.
	if fronts.winter.courtyards.is_empty(): return
	var camera := get_viewport().get_camera_3d()
	if camera==null: return
	var eye := camera.global_position
	if eye.distance_squared_to(_last_eye)<.16: return
	_last_eye = eye
	var radius := 98. if fronts.winter.mobile else 148.
	for back in get_tree().get_nodes_in_group("morozov_tower_courts"):
		var offset: Vector3 = eye-back.global_position
		if offset.length_squared()>radius*radius: continue
		var local_eye: Vector3 = back.to_local(eye)
		back.visible = not fronts.winter.court_hidden(local_eye,back.get_meta("roof_height"))

func _physics_process(dt: float):
	if not is_instance_valid(scene): return
	if active and country.tick(dt): return
	if night_city:
		night_city.update(scene.player)
		return
	var p: Vector3 = scene.player.position
	if xinhai:
		if not active: p.x = clampf(p.x,11751.,12249.)
		if not active: p.z = clampf(p.z,-349.,349.)
		if p.y < -3.:
			p = Xinhai.HUB+Vector3(0,1,43)
			scene.player.velocity = Vector3.ZERO
	elif not active:
		p.x = clampf(p.x,7001 if aurelia else -2999,8999 if aurelia else 4999)
		p.z = clampf(p.z,-999 if aurelia else -1999,999 if aurelia else 5999)
	scene.player.position = p
	stream(p)
	if not active: return
	seconds = maxf(0,seconds-dt)
	district = region(p)
	if xinhai:
		canal.update(self,p)
		return
	pin.position = relay(district)
	pin.visible = not found_aurelia if aurelia else (signals & (1<<district)) == 0
	if p.distance_to(pin.position)<2.0 and pin.visible and seconds <= 0:
		if district < 8:
			signals |= 1<<district
			scene.world.progress["relays"] = signals
			scene.world.save_world()
		if aurelia:
			found_aurelia = true
			chapter.unlock()
		message = NOTES[district]
		seconds = 6

func status() -> String:
	if country.outside: return country.blocked if country.blocked else "Межгород · Свободный путь"
	if bus.riding: return "Автобус · "+NAMES[bus.destination]+" · "+str(ceili(bus.TOTAL-bus.elapsed))+" с"
	if bus.waiting and bus.nearby(): return "Ждём автобус · "+NAMES[bus.destination]+" · M для отмены"
	if bus.nearby() and seconds<=0.: return NAMES[district]+" · Остановка · M для выбора рейса"
	if night_city: return night_city.status(scene.player)
	if xinhai: return canal.status(scene.player,self)
	var title := str(NAMES[district])
	if seconds > 0: return title+"\n"+message
	if district == 8: return chapter.status()
	if not aurelia and signals == 255: return title+"\nСигнал собран · Аурелия открыта на карте"
	if signals & (1<<district): return title+"\nЗапись получена · Выбери следующий район на карте"
	var offset: Vector3 = relay(district)-scene.player.position
	var local: Vector3 = scene.player.global_basis.inverse()*offset
	var arrow := "↑" if -local.z > absf(local.x) else ("↓" if local.z > absf(local.x) else ("←" if local.x < 0 else "→"))
	return title+"\n%s  Ретранслятор · %d м" % [arrow,offset.length()]

func _station(body: StaticBody3D, id: int, items: Array):
	# Each open-front shelter faces the road. Local X points away from it.
	var origin: Vector3 = STOPS[id]
	var side := signf(origin.x)
	var accent := Color(COLORS[id]).lightened(.22)
	if id<8:
		preload("res://native/morozov_street_kit.gd").station(body,origin,id,accent)
		preload("res://native/morozov_street_kit.gd").roadside(body,origin,id,self)
	var dark := Color("263c45")
	var trim := Color("c6c4b4")
	for part in [
		[Vector3(2.7,1.65,0),Vector3(.18,3.5,6),accent],
		[Vector3(0,3.4,0),Vector3(6.6,.25,6.6),trim],
		[Vector3(0,1.6,-3),Vector3(5.4,3.4,.16),accent],
		[Vector3(1.75,1.6,3),Vector3(1.9,3.4,.16),accent],
		[Vector3(1.84,.62,0),Vector3(1.4,1.35,2.7),dark],
		[Vector3(1.84,1.35,0),Vector3(1.47,.09,2.8),trim],
		[Vector3(2.2,1.87,0),Vector3(.4,1,2.5),dark]]:
		var at: Vector3 = origin + Vector3(side,1,1)*part[0]
		items.append([at,part[1],part[2],Finish.CEMENT if part[2] == accent else Finish.METAL])
		_solid(body,at,part[1])
	for i in 6:
		items.append([origin+Vector3(side*1.98,1.91,-1+i*.4),Vector3(.08,.33,.21),Color("88bfae") if i%2 else Color("d59056")])
	for i in 3:
		items.append([origin+Vector3(side*1.07,.33+i*.34,0),Vector3(.13,.05,2.2),trim])
	items.append([origin+Vector3(0,3.19,0),Vector3(.42,.12,2.5),Color("fff2ab")])
	var light := OmniLight3D.new()
	light.position = origin+Vector3.UP*2.8
	light.light_color = Color("ffce87")
	light.light_energy = 2.4
	light.omni_range = 6
	light.shadow_enabled = false
	body.add_child(light)
	var sign_text := Label3D.new()
	sign_text.text = NAMES[id].to_upper()
	sign_text.position = origin+Vector3(0,3.92,0)
	sign_text.pixel_size = .006
	sign_text.font_size = 49
	sign_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_text.modulate = Color("ffdfa0")
	sign_text.visibility_range_end = 85
	body.add_child(sign_text)
