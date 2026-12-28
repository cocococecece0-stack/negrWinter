extends Node3D
## A district landmark is owned by its streamed tile, not by the mission.
const NAMES := ["Читальный зал","Кафе «Медь»","Зимний сад","Метеостанция"]
const SIGNS := ["EXCHANGE   /   READING ROOM","COPPER   /   CAFÉ","VIADUCT   /   BOTANICA","GLASS POINT   /   WEATHER"]
const COLORS := [Color("548396"),Color("ac5a37"),Color("416952"),Color("565b84")]
const LIGHTS := [Color("ffdcaa"),Color("ffb56d"),Color("d6ffd1"),Color("a3dfff")]
const DARK := Color("20313b")
const STONE := Color("ddcfb8")
const BRASS := Color("d79b57")
const CONSOLE := Vector3(0,1.,2.5)
const MODES := [8,3,2,2]
var city
var district: int
var half_width: float
var back: float
var front: float
var key: String
var mode := 0
var lit := true
var parts := []
var placements: Array[Transform3D] = []
var fixtures := []
var glass := StandardMaterial3D.new()
var glow := StandardMaterial3D.new()
var lamps: Array[OmniLight3D] = []
var doors: Array[AnimatableBody3D] = []
var aperture := 0.
var visitor_near := false
var display := Label3D.new()
var feature: Node3D
var switch_position: Vector3
var last_weather := -1
var failure := 0.

func setup(manager, area: int, width: float, depth: float):
	city = manager
	district = area
	half_width = width*.5
	back = depth*.5
	front = -back+2.2
	switch_position = Vector3(2.65,1.25,front+.32)
	key = "aurelia_venue_%d" % area
	var data = city.scene.world.progress.get(key,{})
	if data is Dictionary:
		var stored = data.get("mode",0)
		if stored is int or stored is float: mode = clampi(int(stored),0,MODES[area]-1)
		lit = data.get("lit",true)!=false
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.38,.66,.74,.22)
	glass.roughness = .13
	glass.metallic_specular = .75
	glow.emission_enabled = true
	glow.emission = LIGHTS[area]
	_shell()
	_entry()
	_lighting()
	match area:
		0: _library()
		1:
			_cafe()
			_furnish()
		2: _garden()
		3: _observatory()
	city.chapter.fittings.interior(self,area,back,half_width)
	city._batch(self,parts,city.basic)
	get_child(-1).material_override = city.chapter.art.panels
	parts.clear()
	city._batch(self,fixtures,glow)
	fixtures.clear()
	_refresh()

func _box(p: Vector3, size: Vector3, color: Color, finish := 3, solid := false):
	parts.append([p,size,color,finish])
	if solid: city._solid(get_parent(),position+p,size)

func _pane(parent: Node3D, p: Vector3, size: Vector3, mat: Material):
	if parent==self and mat==glow:
		fixtures.append([p,size,Color.WHITE])
		return
	var panel := MeshInstance3D.new()
	panel.visibility_range_end = 95.
	panel.mesh = city.cube
	panel.position = p
	panel.scale = size
	panel.material_override = mat
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(panel)

func _label(label: Label3D, caption: String, p: Vector3, scale_px: float, distance: float):
	label.text = caption
	label.position = p
	label.rotation.y = PI
	label.font_size = 48
	label.pixel_size = scale_px
	label.modulate = LIGHTS[district]
	label.visibility_range_end = distance
	label.outline_size = 4
	add_child(label)

func _shell():
	var w := half_width*2.
	var depth := back-front
	var center := (back+front)*.5
	var accent: Color = COLORS[district]
	var floor_mat: ShaderMaterial = city.chapter.floors[district]
	var slab := Vector3(w,.18,back*2.)
	_pane(self,Vector3(0,-.16,0),slab,floor_mat)
	city._solid(get_parent(),position+Vector3(0,-.16,0),slab)
	_box(Vector3(0,4.8,0),Vector3(w+.3,.24,back*2.+.3),DARK,3)
	_box(Vector3(0,2.32,back),Vector3(w,4.8,.3),accent,4,true)
	for side in [-1,1]:
		_box(Vector3(side*half_width,2.32,center),Vector3(.3,4.8,depth),accent,4,true)
		_box(Vector3(side*(half_width-.21),.3,center),Vector3(.12,.7,depth),DARK)
		_box(Vector3(side*1.78,-.053,center),Vector3(.045,.012,depth),BRASS)
		_box(Vector3(side*(half_width-.48),2.33,-back+.45),Vector3(.76,4.82,.82),accent,4,true)
		for y in [.16,4.38]:
			_box(Vector3(side*(half_width-.48),y,-back+.45),Vector3(.88,.16,.94),BRASS)
		for i in 7:
			var z := lerpf(front+.4,back-.4,i/6.)
			_box(Vector3(side*(half_width-.23),2.28,z),Vector3(.16,4.6,.08),BRASS)
	for i in 6:
		var z := lerpf(front+.4,back-.4,i/5.)
		_box(Vector3(0,4.6,z),Vector3(w-.3,.18,.18),BRASS)
		_box(Vector3(0,-.059,z),Vector3(w-.3,.008,.022),DARK)
	_box(Vector3(0,4.04,front),Vector3(w,1.3,.35),accent,3,true)
	_box(Vector3(0,3.48,-back+.25),Vector3(w-.6,.15,1.48),DARK)
	_box(Vector3(0,4.05,-back+.25),Vector3(w-1.,1.05,.21),DARK)
	# Brass valance with recessed, switchable lighting in the existing glow batch.
	for i in 2:
		_box(Vector3(0,3.56+i*.96,-back+.12),Vector3(w-.85,.064,.11),BRASS)
	for i in 9:
		var x := (i-4)*(w-1.8)/9.
		_box(Vector3(x,3.37,-back+.1),Vector3(.95,.08,.34),BRASS)
		_pane(self,Vector3(x,3.31,-back+.1),Vector3(.81,.045,.21),glow)
	_label(Label3D.new(),SIGNS[district],Vector3(0,4.05,-back+.12),.012,80.)
	_label(Label3D.new(),NAMES[district],Vector3(0,3.96,front-.21),.008,28.)

func _entry():
	for side in [-1,1]:
		var span := half_width-1.6
		var x: float = side*(1.6+span*.5)
		_box(Vector3(x,.28,front),Vector3(span,.7,.28),DARK)
		_pane(self,Vector3(x,2.,front),Vector3(span,2.78,.065),glass)
		city._solid(get_parent(),position+Vector3(x,1.65,front),Vector3(span,3.5,.14))
		for j in 5:
			var px: float = side*(1.6+j*span*.25)
			_box(Vector3(px,1.65,front),Vector3(.085,3.5,.18),BRASS)
		_box(Vector3(x,2.8,front),Vector3(span,.08,.15),BRASS)
		_box(Vector3(x,.66,front),Vector3(span,.08,.51),BRASS)
		for bay in 4:
			var center: float = side*(1.6+(bay+.5)*span*.25)
			_pane(self,Vector3(center,3.26,front+.14),Vector3(span*.21,.07,.09),glow)
		var door := AnimatableBody3D.new()
		door.sync_to_physics = false
		add_child(door)
		doors.append(door)
		door.position = Vector3(side*.8,1.64,front-.18)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.6,3.43,.09)
		col.shape = shape
		door.add_child(col)
		_pane(door,Vector3.ZERO,shape.size,glass)
		var frame := []
		for edge in [-1,1]:
			frame.append([Vector3(edge*.765,0,0),Vector3(.07,3.43,.13),BRASS,3])
			frame.append([Vector3(0,edge*1.65,0),Vector3(1.6,.12,.13),DARK,3])
		frame.append([Vector3(0,-.48,0),Vector3(1.6,.08,.12),STONE,0])
		# Pulls travel with each leaf, clear of the switch and the fixed jamb.
		frame.append([Vector3(-side*.61,-.31,-.13),Vector3(.056,.86,.06),BRASS,3])
		for h in [-.69,.07]:
			frame.append([Vector3(-side*.61,h,-.08),Vector3(.07,.058,.15),BRASS,3])
		city._batch(door,frame,city.basic)
		door.get_child(-1).visibility_range_end = 95.
	_box(switch_position,Vector3(.4,.62,.22),DARK)
	_pane(self,switch_position+Vector3(0,0,.12),Vector3(.21,.3,.04),glow)

func _lighting():
	for side in [-1,1]:
		var p := Vector3(side*3.65,4.21,.6)
		_box(p+Vector3.UP*.26,Vector3(.08,.52,.08),BRASS)
		_box(p,Vector3(3.1,.22,.61),DARK)
		_pane(self,p-Vector3.UP*.13,Vector3(2.98,.07,.52),glow)
		var lamp := OmniLight3D.new()
		lamp.position = p-Vector3.UP*.25
		lamp.light_color = LIGHTS[district]
		lamp.light_energy = 3.6
		lamp.omni_range = 8.2
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 19.
		lamp.distance_fade_length = 12.
		lamp.shadow_enabled = false
		add_child(lamp)
		lamps.append(lamp)
	_box(CONSOLE-Vector3.UP*.54,Vector3(2.25,1.05,1.36),DARK,3,true)
	_box(CONSOLE,Vector3(2.36,.1,1.48),BRASS,3,true)
	_pane(self,CONSOLE+Vector3(0,.066,-.36),Vector3(1.48,.03,.48),glow)
	_box(Vector3(0,2.54,back-.21),Vector3(8.9,2.56,.14),DARK)
	_label(display,"",Vector3(0,2.54,back-.3),.006,32.)
	display.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	display.width = 1320

func _library():
	for side in [-1,1]:
		for i in 3:
			var p := Vector3(side*(half_width-1.),0,lerpf(front+2.4,back-2.4,i*.5))
			_box(p+Vector3.UP*1.64,Vector3(1.28,3.4,3.65),DARK,3,true)
			for shelf in 5:
				_box(p+Vector3(-side*.65,.38+shelf*.56,0),Vector3(.35,.08,3.62),BRASS)
				for book in 12:
					var h := .29+.042*posmod(book*7+i*5+shelf*2,5)
					var tint: Color = [STONE,BRASS,COLORS[0],COLORS[1],COLORS[2]][posmod(book+shelf*3+i,5)]
					_box(p+Vector3(-side*.69,.42+shelf*.56+h*.5,book*.28-1.54),Vector3(.22,h,.245),tint,0)
		_box(Vector3(side*4.4,.7,-.3),Vector3(1.6,.14,5.2),STONE,4,true)
		for z in [-2.35,1.75]:
			_box(Vector3(side*4.4,.26,z),Vector3(1.28,.68,.25),DARK,3,true)
			_box(Vector3(side*4.4,1.,z),Vector3(.055,.5,.055),BRASS)
			_pane(self,Vector3(side*4.4,1.25,z),Vector3(.64,.12,.27),glow)
		for z in [-1.6,.98]:
			_box(Vector3(side*3.12,.27,z),Vector3(.79,.68,1.2),COLORS[0],0,true)

func _cafe():
	for side in [-1,1]:
		for z in [-2.8,.45,3.7]:
			var pos := Vector3(side*4.45,-.067,z)
			city._solid(get_parent(),position+pos+Vector3.UP*.4,Vector3(1.,.82,1.92))
		var counter := Vector3(side*(half_width-1.34),.5,.45)
		_box(counter,Vector3(1.7,1.12,8.4),COLORS[1],3,true)
		_box(counter+Vector3.UP*.61,Vector3(1.9,.12,8.6),STONE,4,true)
		for j in 22:
			_box(counter+Vector3(-side*.88,0,j*.38-4.),Vector3(.045,1.03,.09),BRASS)
		for j in 4:
			_box(counter+Vector3(0,.88,j*.68-.9),Vector3(.4,.5,.42),DARK)
	# Seating from the arcade continues along the back of the room.
	for x in [-4,0,4]:
		if x!=0:
			var guest := preload("res://native/aurelia_walker.gd").new()
			guest.seated = true
			guest.setup(Color("786050") if x<0 else Color("263347"),7+x,"Office")
			guest.position = Vector3(x,.595-.454*guest.scale.y,back-1.31)
			_box(Vector3(x,guest.position.y-.034,back-1.792),Vector3(1.28,.054,.34),DARK,3)
			for axis in [-.56,.56]:
				_box(Vector3(x+axis,guest.position.y*.5-.055,back-1.792),Vector3(.059,guest.position.y+.05,.269),BRASS)
			add_child(guest)
		_box(Vector3(x,.27,back-1.1),Vector3(2.8,.65,.84),COLORS[1],0,true)
		_box(Vector3(x,.79,back-.77),Vector3(2.8,.48,.17),DARK)
	var speaker := AudioStreamPlayer3D.new()
	speaker.position = CONSOLE+Vector3.UP
	speaker.volume_db = -14.
	speaker.unit_size = 3.
	speaker.max_distance = 13.
	add_child(speaker)
	feature = speaker
	for side in [-1,1]:
		_box(CONSOLE+Vector3(side*.81,.38,.27),Vector3(.48,.64,.43),DARK)
		for j in 5:
			_box(CONSOLE+Vector3(side*.81,.19+j*.09,.05),Vector3(.41,.025,.025),BRASS)

func _garden():
	for side in [-1,1]:
		var planter := Vector3(side*5.25,.22,.36)
		_box(planter,Vector3(3.4,.59,10.),STONE,4,true)
		_box(planter+Vector3.UP*.32,Vector3(3.1,.09,9.68),Color("385340"),0)
		for j in 3:
			var basis := Basis(Vector3.UP,j*1.7+side).scaled(Vector3.ONE*(.31 if j!=1 else .389))
			placements.append(Transform3D(basis,planter+Vector3(0,.36,j*3.25-3.25)))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("4c9eac")
	water.roughness = .09
	water.metallic_specular = .82
	_pane(self,CONSOLE+Vector3(0,.08,.26),Vector3(2.1,.04,.83),water)
	var jets := GPUParticles3D.new()
	jets.position = CONSOLE+Vector3(0,.12,.26)
	jets.amount = 160
	jets.lifetime = 1.
	jets.visibility_aabb = AABB(Vector3(-1.4,-.4,-.7),Vector3(2.8,2.5,1.4))
	# Keep the immutable particle material and droplet mesh across tile reloads.
	if not city.chapter.fountain_spray:
		var spray := ParticleProcessMaterial.new()
		spray.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		spray.emission_box_extents = Vector3(.84,.01,.04)
		spray.direction = Vector3.UP
		spray.spread = 3.
		spray.initial_velocity_min = 4.7
		spray.initial_velocity_max = 5.3
		spray.gravity = Vector3(0,-10,0)
		var drop := SphereMesh.new()
		drop.radius = .022
		drop.height = .098
		drop.radial_segments = 6
		drop.rings = 3
		drop.material = water
		city.chapter.fountain_spray = spray
		city.chapter.fountain_drop = drop
	jets.process_material = city.chapter.fountain_spray
	jets.draw_pass_1 = city.chapter.fountain_drop
	jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jets)
	feature = jets

# Warm the floor variants and the exact cafe multimeshes on city entry.
# The temporary invisible instances register their pipelines with the RD
# renderer. No viewport, light, draw or collision is added to the street.
static func prepare(chapter):
	for area in 4:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://native/aurelia_floor.gdshader")
		preload("res://native/street_finish.gd").bind(mat,"stone","marble_01")
		mat.set_shader_parameter("accent",COLORS[area])
		mat.set_shader_parameter("diagonal",area==1 or area==3)
		mat.set_shader_parameter("tile_size",[1.25,.62,.85,1.55][area])
		chapter.floors.append(mat)
	var tables: Array[Transform3D] = []
	for side in [-1,1]:
		for z in [-2.8,.45,3.7]:
			tables.append(Transform3D(Basis.IDENTITY,Vector3(side*4.45,-.067,z)))
	chapter.venue_meshes[1] = _batches(1,tables)
	for batch in chapter.venue_meshes[1]:
		var warmer := MultiMeshInstance3D.new()
		warmer.visible = false
		warmer.multimesh = batch
		chapter.add_child(warmer)
		warmer.queue_free()

static func _batches(area: int, transforms: Array[Transform3D]) -> Array:
	var path := "res://assets/streetscape/outdoor_table_chair_set_01/outdoor_table_chair_set_01.gltf" if area==1 else "res://assets/environment/broadleaf_0_far.glb"
	var source := load(path).instantiate() as Node3D
	var groups := []
	for node in source.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = node.mesh
		if area==2:
			mesh = mesh.duplicate()
			_tree_materials(mesh)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i,transforms[i]*node.transform)
		groups.append(batch)
	source.free()
	return groups

func _furnish():
	var cache: Dictionary = city.chapter.venue_meshes
	if not cache.has(district):
		cache[district] = _batches(district,placements)
	for group in cache[district]:
		var item := MultiMeshInstance3D.new()
		item.multimesh = group
		item.visibility_range_end = 54.
		item.visibility_range_end_margin = 5.
		add_child(item)
	placements.clear()

static func _tree_materials(mesh: Mesh):
	var bark := preload("res://native/vegetation/wood.gd").bark(false)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://native/aurelia_canopy.gdshader")
	leaves.set_shader_parameter("foliage",load("res://assets/environment/broadleaf_foliage.png"))
	leaves.set_shader_parameter("cutoff",.4)
	mesh.surface_set_material(0,bark)
	mesh.surface_set_material(1,leaves)

func _observatory():
	# Layered chart wall and a physical needle that follows the weather map.
	for side in [-1,1]:
		var bank := Vector3(side*5.6,.44,.6)
		_box(bank,Vector3(2.2,1.,8.2),DARK,3,true)
		for j in 4:
			var panel := bank+Vector3(side*.37,1.32,j*2.-3.)
			_box(panel,Vector3(.18,1.58,1.85),DARK)
			for col in 8:
				var h := .22+.12*posmod(col*col+3*j+col,8)
				_pane(self,panel+Vector3(-side*.108,h*.5-.58,col*.2-.7),Vector3(.035,h,.12),glow)
	_box(CONSOLE+Vector3(0,.87,.58),Vector3(2.2,1.65,.12),DARK)
	for j in 13:
		var angle := lerpf(-1.1,1.1,j/12.)
		_box(CONSOLE+Vector3(sin(angle)*.94,.52+cos(angle)*.94,.5),Vector3(.05,.09,.05),STONE,0)
	feature = Node3D.new()
	add_child(feature)
	feature.position = CONSOLE+Vector3(0,.52,.43)
	_pane(feature,Vector3.UP*.43,Vector3(.05,.88,.055),glow)

func _refresh():
	glow.albedo_color = LIGHTS[district] if lit else Color("646664")
	glow.emission_energy_multiplier = 1.8 if lit else .06
	for lamp in lamps: lamp.visible = lit
	match district:
		0: display.text = "%02d / %s\n%s" % [mode+1,city.NAMES[mode],city.NOTES[mode]]
		1:
			display.text = ["Музыкальный автомат","01   /   Медный свет","02   /   После дождя"][mode]
			var player := feature as AudioStreamPlayer3D
			if mode==0:
				player.stop()
				player.stream = null
			elif player.stream!=city.chapter.tunes.get(mode) or not player.stream:
				if not city.chapter.tunes.has(mode): city.chapter.tunes[mode] = _melody(mode)
				player.stream = city.chapter.tunes[mode]
		2:
			display.text = "Фонтан   /   "+("Вода подана" if mode==1 else "Насос выключен")
			(feature as GPUParticles3D).emitting = mode==1 and to_local(city.scene.player.global_position).length_squared()<900.
		3:
			mode = int(city.chapter.raining)
			last_weather = mode+2*int(city.chapter.night)+4*int(city.chapter.daytime)
			display.text = ("НОЧЬ" if city.chapter.night else ("ДЕНЬ" if city.chapter.daytime else "ЗАКАТ"))+"   /   "+("ДОЖДЬ" if mode else "ЯСНО")
			feature.rotation.z = -.88 if mode else .88

func _physics_process(dt: float):
	if not city.aurelia or city.scene.transit.opened: return
	var p := to_local(city.scene.player.global_position)
	if not placements.is_empty() and p.length_squared()<8100.: _furnish()
	if district==3 and last_weather!=int(city.chapter.raining)+2*int(city.chapter.night)+4*int(city.chapter.daytime): _refresh()
	if district==2:
		var spray := feature as GPUParticles3D
		var active := mode==1 and p.length_squared()<900.
		if spray.emitting!=active: spray.emitting = active
	if district==1 and mode>0:
		var player := feature as AudioStreamPlayer3D
		var near := p.distance_squared_to(CONSOLE)<169.
		if near and not player.playing: player.play()
		elif not near and player.playing: player.stop()
	failure = maxf(0.,failure-dt)
	var open := visitor_near or (absf(p.x)<2.3 and absf(p.z-front)<4.5 and p.y<3.6)
	var next := move_toward(aperture,1. if open else 0.,dt*3.)
	if aperture==next: return
	aperture = next
	var x := .8+1.62*smoothstep(0.,1.,aperture)
	doors[0].position.x = -x
	doors[1].position.x = x

func control(p: Vector3) -> int:
	var at := to_local(p)
	if at.z<=front+.3 or at.z>=back: return -1
	if at.distance_to(switch_position)<1.9: return 0
	if at.distance_to(CONSOLE)<2.55: return 1
	return -1

func prompt(p: Vector3, button: String) -> String:
	var target := control(p)
	if target<0: return ""
	if failure>0.: return "Не удалось сохранить изменение"
	var action := "Выключить свет" if lit else "Включить свет"
	if target==1:
		match district:
			0: action = "Следующая запись Лики"
			1: action = "Сменить мелодию" if mode<2 else "Остановить музыку"
			2: action = "Выключить фонтан" if mode else "Включить фонтан"
			3: action = "Остановить дождь" if city.chapter.raining else "Включить дождь"
	return "%s\n%s · %s" % [NAMES[district],button,action]

func use(p: Vector3) -> bool:
	var target := control(p)
	if target<0: return false
	var world = city.scene.world
	var weather := target==1 and district==3
	var field := "aurelia_rain" if weather else key
	var old = world.progress.get(field)
	var existed: bool = world.progress.has(field)
	var new_mode: int = (mode+1)%MODES[district] if target==1 else mode
	var new_lit := not lit if target==0 else lit
	if weather: world.progress[field] = not city.chapter.raining
	elif district==3: world.progress[field] = {"lit":new_lit}
	else: world.progress[field] = {"lit":new_lit,"mode":new_mode}
	if not world.save_world():
		if existed: world.progress[field] = old
		else: world.progress.erase(field)
		failure = 2.
		return true
	failure = 0.
	if weather: city.chapter.set_rain(world.progress[field],false)
	mode = new_mode
	lit = new_lit
	_refresh()
	return true

# Two original eight-note loops, generated once on selection. No external audio.
func _melody(index: int) -> AudioStreamWAV:
	var notes := [57,64,68,71,69,64,61,59] if index==1 else [62,69,72,76,74,72,65,60]
	var samples := PackedByteArray()
	samples.resize(8*4000*2)
	for j in 8:
		var hz := 440.*pow(2.,(notes[j]-69)/12.)
		for i in 4000:
			var t := i/8000.
			var envelope := minf(1.,t*75.)*exp(-7.*t)*minf(1.,(.5-t)*50.)
			var angle := TAU*hz*t
			var value := (sin(angle)+.21*sin(angle*2.))*envelope
			samples.encode_s16((j*4000+i)*2,roundi(value*17500.))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 8000
	sound.data = samples
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = 32000
	return sound
