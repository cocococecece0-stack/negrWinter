extends Node3D
## The city generates street prop placeholders in its shared basic batch.
## This adapter operates once per new tile. It leaves the city generator,
## its RNG, surface data, lights and physical bodies under their original owner.
const Kit = preload("res://native/morozov_props/kit.gd")
const Transit = preload("res://native/morozov_props/transit.gd")
const Coach = preload("res://native/morozov_props/coach.gd")
const Port = preload("res://native/morozov_props/port.gd")
const Instances = preload("res://native/morozov_props/instances.gd")
var _cargo: Instances
const STYLES := ["swan","gantry","gantry","gantry","swan","swan","gantry","gantry"]
const STRIDE := 20 # Transform3D (12), color (4), custom data (4)
var _centre_id := 0
var _poses := {}
var _batches := {}
var _light_eye := Vector3.INF
var _verge := preload("res://native/morozov_winter/verge.gd").new()
var _forecourt := preload("res://native/morozov_props/forecourt.gd").new()
var _pool := preload("res://native/morozov_props/pools.gd").new()
var _eye := Vector3.INF
var _look := Vector3.ZERO
var _up := Vector3.ZERO
var _projection := Projection()

static func install(city):
	if city.has_node("MorozovProps"): return
	var stream := new()
	stream.name = "MorozovProps"
	city.add_child(stream)
	city.scene.get_node("Weather").weather_changed.connect(stream._weather)

func _weather(mode: int):
	_light_eye = Vector3.INF
	_forecourt.sync(self,mode)
	_pool.active = mode==1
	if not _pool.active:
		_pool.blackout()
	_reflect(get_parent().basic)
	_eye = Vector3.INF
	for id in _batches:
		Kit.finish(id).set_shader_parameter("service_power",1. if mode==1 else 0.)
		var stop: WeakRef = Kit.finishes.get(Vector2i(id,Kit.Library.STOP))
		if stop and stop.get_ref():
			stop.get_ref().set_shader_parameter("night",float(mode==1))

# All four components must match both the size and placement before
# retiring a lamp. Keys are in tile-local metres rounded to millimetres.
static func _lamps(centre: bool) -> Dictionary:
	var spec := {}
	for side in [-1,1]:
		for z in [-39,-19,19,39]:
			if centre and absi(z)==19: continue
			spec[Vector3i(7500*side,2950,z*1000)] = Vector3i(140,6000,140)
			spec[Vector3i(6800*side,5880,z*1000)] = Vector3i(1600,160,380)
			spec[Vector3i(6800*side,5765,z*1000)] = Vector3i(1250,96,300)
			spec[Vector3i(7500*side,280,z*1000)] = Vector3i(290,720,290)
	return spec

static func compact(raw: PackedFloat32Array, spec: Dictionary) -> PackedFloat32Array:
	# Preserve the order and exact floats of all unrelated instances. Never
	# drop a partial set when another branch changes a prop's layout.
	var rest := PackedFloat32Array()
	var seen := {}
	for i in range(0,raw.size(),STRIDE):
		var p := Vector3i((Vector3(raw[i+3],raw[i+7],raw[i+11])*1000.).round())
		if spec.has(p) and not seen.has(p):
			var size := Vector3i((Vector3(raw[i],raw[i+5],raw[i+10])*1000.).round())
			# Authored placeholder transforms are axis aligned. A rotated or
			# sheared record at the same origin belongs to a different prop.
			if spec[p]==size and raw[i+1]==0. and raw[i+2]==0. and raw[i+4]==0. and raw[i+6]==0. and raw[i+8]==0. and raw[i+9]==0.:
				seen[p] = true
				continue
		rest.append_array(raw.slice(i,i+STRIDE))
	return rest if seen.size()==spec.size() else raw

static func retire(tile: StaticBody3D, material: Material, spec: Dictionary) -> bool:
	for node in tile.get_children():
		if not node is MultiMeshInstance3D or node.material_override!=material: continue
		var mm: MultiMesh = node.multimesh
		if not mm.use_colors or not mm.use_custom_data or mm.transform_format!=MultiMesh.TRANSFORM_3D:
			continue
		var raw := mm.buffer
		# Dummy has no instance storage. Placement and collisions can still
		# be exercised headless. The visual filter is verified on a device.
		if raw.is_empty() and DisplayServer.get_name()=="headless": return true
		if raw.size()!=mm.instance_count*STRIDE: return false
		# A previous swap on this tile may have left a hidden tail.
		var capacity := raw.size()
		if mm.visible_instance_count>=0: raw.resize(mm.visible_instance_count*STRIDE)
		var kept := compact(raw,spec)
		if kept.size()==raw.size(): return false
		var count := kept.size()/STRIDE
		kept.resize(capacity)
		mm.buffer = kept
		mm.visible_instance_count = count
		return true
	return false

static func layout(centre: bool) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for side in [-1,1]:
		for z in [-39,-19,19,39]:
			if centre and absi(z)==19: continue
			result.append(Transform3D(Basis(Vector3.UP,0. if side<0 else PI),Vector3(7.5*side,-.08,z)))
	return result

func _rebuild(city) -> void:
	_poses.clear()
	if _cargo: _cargo.clear()
	var freight := Port.footprint()
	for tile in city.tiles.values():
		var id: int = city.region(tile.position)
		if id>=8: continue
		Coach.berth(city,tile,id)
		var centre: bool = tile.position==Vector3.ZERO
		var station: Node3D = tile.get_node_or_null("WaitingRoom")
		if station and not station.has_node("Receiver"):
			if retire(tile,city.basic,Transit.receiver(station.position)):
				Transit.fit_receiver(station,id)
		if station and not station.has_node("Shelter"):
			if retire(tile,city.basic,Transit.panels(station.position)):
				Transit.fit_panels(station,id)
		if id==3 and (tile.has_meta("port_boxes") or retire(tile,city.basic,freight)):
			if not _cargo:
				_cargo = Instances.new(self,"freight",3,Kit.Library.FREIGHT,31. if Kit.Visual.mobile() else 46.)
				_cargo.shadow_box(Vector3(2.61,2.87,11.29),Vector3.UP*1.416,78. if Kit.Visual.mobile() else 141.)
			tile.set_meta("port_boxes",true)
			Port.add_boxes(_cargo,tile.position,freight)
		if not tile.has_meta("street_lamps"):
			if not retire(tile,city.basic,_lamps(centre)): continue
			tile.set_meta("street_lamps",true)
		if not _poses.has(id): _poses[id] = []
		for pose in layout(centre):
			_poses[id].append(pose.translated(tile.position))
	for id in _batches.keys():
		if not _poses.has(id):
			for batch in _batches[id]: batch.queue_free()
			_batches.erase(id)
	for id in _poses:
		if not _batches.has(id):
			_batches[id] = [Kit.batch(self,STYLES[id],id,false),Kit.batch(self,STYLES[id],id,true)]
	if _cargo and _cargo.poses.is_empty():
		_cargo.release()
		_cargo = null
	_verge.rebuild(self,city,_poses)
	_forecourt.contact(city)
	_weather(city.scene.get_node("Weather").mode)

# Mirror only two emitter records, including on desktop. Independent of
# the hub capture. Inactive lights never leave a stale highlight.
func _reflect(material: ShaderMaterial):
	for i in 2:
		var socket := Vector4.ZERO
		if i<_pool.lights.size() and _pool.lights[i].visible:
			var lamp := _pool.lights[i]
			var p: Vector3 = lamp.global_position
			socket = Vector4(p.x,p.y,p.z,lamp.light_energy/17.8)
		material.set_shader_parameter("socket_a" if i==0 else "socket_b",socket)

func _process(_dt: float):
	var city = get_parent()
	var tile: Node = city.tiles.get(city.center)
	if not tile:
		if _pool.active and _light_eye.is_finite():
			_pool.blackout()
			_reflect(city.basic)
		_light_eye = Vector3.INF
		_eye = Vector3.INF
		return
	if tile.get_instance_id()!=_centre_id:
		_centre_id = tile.get_instance_id()
		_rebuild(city)
		_eye = Vector3.INF
	if _poses.is_empty():
		if _light_eye.is_finite():
			_pool.blackout()
			_reflect(city.basic)
			_light_eye = Vector3.INF
		return
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var pos := cam.global_position
	if _pool.active and pos.distance_squared_to(_light_eye)>.0064:
		_light_eye = pos
		_pool.update(self,pos,_poses,STYLES)
		_reflect(city.basic)
	var forward := -cam.global_basis.z
	var projection := cam.get_camera_projection()
	if (pos.distance_squared_to(_eye)<.64 and forward.dot(_look)>.999
			and cam.global_basis.y.dot(_up)>.999 and _projection==projection): return
	_eye = pos
	_look = forward
	_up = cam.global_basis.y
	_projection = projection
	# One near and one distant submission per district. A small guard
	# band covers the pole top, bracket and any motion before this refresh.
	var planes := cam.get_frustum()
	if _cargo: _cargo.draw(planes,pos)
	_verge.visible(pos,planes)
	var limit := 22. if Kit.Visual.mobile() else 34.
	for id in _poses:
		var tiers := [[],[]]
		for pose: Transform3D in _poses[id]:
			var point := pose.origin+Vector3.UP*3.
			var dist := pos.distance_to(point)
			var inside := true
			for plane in planes:
				if plane.distance_to(point)>5.5+.06*dist:
					inside = false
					break
			if inside: tiers[int(dist>limit)].append(pose)
		for i in 2: Kit.fill(_batches[id][i],tiers[i])
