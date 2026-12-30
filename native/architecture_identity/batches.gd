extends Node3D
## One renderer per streamed city. Records live exactly as long as their tiles.
## Both LODs have identical anchors. Only changed batches upload new transforms.

const ROOT := "res://assets/architecture_identity/"
# Keep the paired shell until the original reach. Millimetre hardware
# can fold into the shell sooner than the full-storey orders.
const HARDWARE := {"CourtCut":22.,"ColdPorch":30.,"ServicePipe":32.,"Fanlight":39.,"ArcadeShoe":26.,
		"LaneHood":37.,"WharfLeader":27.,"PierCabinet":35.,"BookButtress":31.}
var owners := {}
var bounds_by_tile := {}
var active_tiles := {}
var meshes := {}
var batches := {}
var silhouettes := {}
var material: ShaderMaterial
var furniture: ShaderMaterial
var freight: ShaderMaterial
var showroom: ShaderMaterial
var sky_mode := -2
var changed := true
var previous := Transform3D.IDENTITY
var last_projection := Projection.IDENTITY
var pc := false
var library := ""
var guard: WeakRef

static func attach(body: Node3D, city: String):
	var host := body.get_parent()
	if host==null: return null
	var key := "Orders_"+city
	var renderer = host.get_node_or_null(NodePath(key))
	if renderer==null:
		renderer = new()
		renderer.name = key
		renderer.library = city
		host.add_child(renderer)
		renderer._load_kit()
	var id := body.get_instance_id()
	if not renderer.owners.has(id):
		renderer.owners[id] = []
		body.tree_exiting.connect(renderer._retire.bind(id),CONNECT_ONE_SHOT)
		preload("res://native/urban_art/streetworks.gd").kerbs(renderer,body)
	return renderer

static func bind_plates(target: ShaderMaterial, city_id: String):
	if target.shader==preload("res://native/urban_art/skin.gdshader"):
		target.set_shader_parameter("return_rooms",load("res://assets/xinhai_facades/windows.png"))
	target.set_shader_parameter("colour_plate",load(ROOT+"orders_diff.jpg"))
	target.set_shader_parameter("normal_plate",load(ROOT+"orders_nor_gl.jpg"))
	target.set_shader_parameter("orm_plate",load(ROOT+"orders_arm.jpg"))
	preload("res://native/pbr_refinement/sections.gd").bind(target,city_id)

func _load_kit():
	add_to_group("architecture_orders")
	pc = RenderingServer.get_current_rendering_method()=="forward_plus" and not preload("res://native/morozov_visual_profile.gd").mobile()
	material = ShaderMaterial.new()
	material.shader = preload("res://native/architecture_identity/order.gdshader")
	bind_plates(material,library)
	if library=="xinhai":
		# A painted gantry shares the same slot as lacquered joinery.
		freight = material.duplicate()
		freight.set_shader_parameter("industrial",true)
		showroom = material.duplicate()
		showroom.shader = preload("res://native/horizon/display.gdshader")
		for key in ["district","colour_plate","normal_plate","orm_plate","finish_base","finish_normal","finish_orm"]:
			showroom.set_shader_parameter(key,material.get_shader_parameter(key))
		_append("horizon")
	_append(library)
	_append("street_"+library)
	preload("res://native/urban_art/streetworks.gd").load_orders(self)
	process_priority = 90

func _append(label: String):
	var packed := load(ROOT+label+".glb") as PackedScene
	var scene := packed.instantiate()
	for item in scene.find_children("*","MeshInstance3D",true,false):
		meshes[String(item.name)] = item.mesh
	scene.free()

func place(body: Node3D, style: String, local: Transform3D, reach := 185.):
	if style.begins_with("Street") and not furniture:
		furniture = preload("res://native/urban_art/curb.gd").load_stock(self)
	var pose := body.transform*local
	var bounds: AABB = pose*meshes[style].get_aabb()
	var radius := .5*bounds.size.length()
	var id := body.get_instance_id()
	var box: AABB = bounds_by_tile.get(id,bounds)
	bounds_by_tile[id] = box.merge(bounds)
	var detail := 19. if style.begins_with("Street") or style=="Setts" else float(HARDWARE.get(style,47.))
	owners[id].append([style,pose,bounds.get_center(),radius,reach,"",detail])
	changed = true

func _retire(id: int):
	owners.erase(id)
	bounds_by_tile.erase(id)
	active_tiles.erase(id)
	changed = true
	if owners.is_empty():
		# Re-entering the same chapter in this frame must not reuse a queued node.
		name = "Retired_"+str(get_instance_id())
		hide()
		queue_free()

func _process(_delta):
	if guard!=null:
		var state = guard.get_ref()
		if state!=null:
			if showroom and sky_mode!=state.last_sky:
				sky_mode = state.last_sky
				showroom.set_shader_parameter("hall_night",sky_mode==1)
			visible = not (state.sealed if library=="aurelia" else state.interior)
			if not visible: return
	var cam := get_viewport().get_camera_3d()
	if cam==null: return
	var view := global_transform.affine_inverse()*cam.global_transform
	var projection := cam.get_camera_projection()
	if not changed and last_projection==projection and previous.origin.distance_squared_to(view.origin)<.36 \
			and previous.basis.z.dot(view.basis.z)>.9996 and previous.basis.x.dot(view.basis.x)>.9996:
		return
	previous = view
	last_projection = projection
	var planes := cam.get_frustum()
	var dirty := {}
	var eye := view.origin
	var scale_lod := (1.6 if pc else 1.)*clampf(.7/tan(deg_to_rad(cam.fov*.5)),.8,2.)
	# Reject a whole 100 m cell before walking per-storey records. Only
	# touch an invisible cell once, on the frame it leaves the frustum.
	var frame := global_transform
	for id in bounds_by_tile:
		var tile: AABB = frame*bounds_by_tile[id]
		if not _in_view(tile,planes):
			if active_tiles.erase(id):
				for rec in owners[id]:
					dirty[rec[5]] = true
					rec[5] = ""
			continue
		active_tiles[id] = true
		for rec in owners[id]:
			var radius: float = rec[3]
			var point: Vector3 = rec[2]
			var dist := eye.distance_to(point)-radius
			var next := ""
			# The ticket hall backs are inside solid walls. Keep corner reveals
			# within a small guard band and skip entire occluded elevations.
			var reverse := false
			if showroom and rec[0] in ["GuildScreen","CustomsFan"]:
				var pose: Transform3D = rec[1]
				reverse = pose.basis.z.dot(eye-pose.origin)<-1.1
			if not reverse and dist<rec[4]*(1.45 if pc else 1.) and _on_screen(frame*point,radius+1.5+.03*dist,planes):
				next = rec[0]
				var cutoff: float = rec[6]
				if dist>(cutoff+(.17*cutoff if rec[5]==next else 0.))*scale_lod: next += "Far"
			if next!=rec[5]:
				dirty[rec[5]] = true
				dirty[next] = true
				rec[5] = next
	dirty.erase("")
	if not changed and dirty.is_empty(): return
	if changed:
		for key in batches: dirty[key] = true
	changed = false
	var groups := {}
	for key in dirty: groups[key] = []
	for id in active_tiles:
		for rec in owners[id]:
			if dirty.has(rec[5]): groups[rec[5]].append(rec[1])
	for key in groups: _upload(key,groups[key])

func _in_view(tile: AABB, planes: Array) -> bool:
	var center := tile.get_center()
	var half := tile.size*.5
	for plane in planes:
		if plane.distance_to(center)>plane.normal.abs().dot(half)+13.: return false
	return true

func _on_screen(point: Vector3, margin: float, planes: Array) -> bool:
	for plane in planes:
		if plane.distance_to(point)>margin: return false
	return true

func _instance(key: String, section: Mesh, mode: int) -> MultiMesh:
	var instance := MultiMeshInstance3D.new()
	instance.name = key
	if key.begins_with("Street"):
		instance.material_override = furniture
	elif key.begins_with("CustomsFan") or key.begins_with("GuildScreen"):
		instance.material_override = showroom
	elif key.begins_with("WharfBridge") or key.begins_with("GuideBent") or key.begins_with("XiMain") or key.begins_with("WharfLeader"):
		instance.material_override = freight
	else: instance.material_override = material
	instance.multimesh = MultiMesh.new()
	instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	instance.multimesh.mesh = section
	instance.cast_shadow = mode
	add_child(instance)
	return instance.multimesh

func _upload(key: String, poses: Array):
	if not batches.has(key):
		var distant := key.ends_with("Far")
		var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if distant:
			mode = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif not pc and meshes[key].surface_get_array_index_len(0)>3000:
			# Keep the eave and hall shadow. Do not render individual corbels or
			# pierced petals a second time in every directional cascade.
			mode = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			silhouettes[key] = _instance(key+"Shadow",meshes[key+"Far"],
					GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		batches[key] = _instance(key,meshes[key],mode)
	_write(batches[key],poses)
	if silhouettes.has(key): _write(silhouettes[key],poses)

func _write(mm: MultiMesh, poses: Array):
	if mm.instance_count<poses.size(): mm.instance_count = nearest_po2(poses.size())
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	mm.visible_instance_count = poses.size()
