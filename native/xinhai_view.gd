extends RefCounted
## The distant ring has exactly the same box transforms as the close tiles.
## Repack only when the frustum crosses a tile or an HLOD boundary.
var paving := ShaderMaterial.new()
var skyline := MultiMeshInstance3D.new()
var streets := MultiMeshInstance3D.new()
var last_view := Transform3D.IDENTITY
var last_projection := Projection.IDENTITY
var previous := Vector2i(-999,-999)
var last_mask := -1
var interior := false

func setup(line):
	paving.shader = preload("res://native/xinhai_paving.gdshader")
	for key in ["metal","metal_n","metal_arm","cement","cement_n","cement_arm"]:
		paving.set_shader_parameter(key,line.city.basic.get_shader_parameter(key))
	for batch in [skyline,streets]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = batch==streets
		mm.mesh = line.city.cube
		# 25 lots of 4 towers x (shaft + three steps + core). Streets
		# include up to five complete canal crossings with their railings.
		mm.instance_count = 512 if batch==skyline else 1536
		mm.visible_instance_count = 0
		batch.multimesh = mm
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.material_override = line.city.canal.roofs.blocks.distance_mat if batch==skyline else paving
		line.add_child(batch)

static func outside(planes: Array[Plane], p: Vector3, half: Vector3) -> bool:
	for plane in planes:
		if plane.distance_to(p)>plane.normal.abs().dot(half)+.05: return true
	return false

static func _copy(mm: MultiMesh, source: MultiMesh, origin: Vector3, n: int) -> int:
	for i in source.instance_count:
		var t := source.get_instance_transform(i)
		t.origin += origin
		mm.set_instance_transform(n,t)
		mm.set_instance_color(n,source.get_instance_color(i))
		if mm.use_custom_data: mm.set_instance_custom_data(n,source.get_instance_custom_data(i))
		n += 1
	return n

func update(line, camera: Camera3D):
	var city = line.city
	var view := camera.get_camera_transform()
	var projection := camera.get_camera_projection()
	if previous==city.center and view==last_view and projection==last_projection: return
	var streamed: bool = previous!=city.center
	if streamed: last_mask = -1
	previous = city.center
	last_view = view
	last_projection = projection
	var eye := view.origin
	var planes := camera.get_frustum()
	var perspective := camera.projection==Camera3D.PROJECTION_PERSPECTIVE
	var room = city.tiles.get(Vector2i(roundi(eye.x*.01),roundi(eye.z*.01)))
	var port = room.get_node_or_null("Port") if room else null
	var closed := false
	if port and perspective:
		var v: Vector3 = eye-port.global_position
		closed = (absf(v.x)<12.5 and v.y>0. and v.y<5.22 and v.z*port.bank>25.5 and v.z*port.bank<44.5
			and outside(planes,port.global_position+Vector3(0,2,25.*port.bank),Vector3(2.1,2.2,.32)))
	var mask := 0
	var bit := 1
	for tile in city.tiles.values():
		var batch := tile.get_node_or_null("CanalTowers") as MultiMeshInstance3D
		if not batch: continue
		var center: Vector3 = tile.global_position
		var d := (eye-center).abs()
		var distance := Vector2(maxf(0.,d.x-50.),maxf(0.,d.z-50.)).length()
		var far := distance>85.
		if far and not closed and not outside(planes,center+Vector3.UP*53.,Vector3(51,55,51)):
			mask |= bit
		bit <<= 1
		# Do not remove a caster in a shadow cascade just because it is
		# outside the visible frustum. Only its main pass goes to the ring.
		var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if far or closed else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if batch.cast_shadow!=mode: batch.cast_shadow = mode
		var street := tile.get_node("CanalStreet") as MultiMeshInstance3D
		street.visible = not far and (not closed or tile==room)
		if streamed: street.material_override = paving
		if streamed or interior!=closed:
			for part in tile.get_meta("outside"):
				part.visible = not closed
		var hall = tile.get_node_or_null("Port")
		if hall:
			var local: Vector3 = eye-hall.global_position
			var outside_room: bool = local.z*hall.bank<24.6
			var door := outside(planes,hall.global_position+Vector3(0,2,25.*hall.bank),Vector3(2.15,2.2,.4))
			var visible_inside: bool = not perspective or (not outside_room and absf(local.x)<13.2 and local.z*hall.bank<45.2 and local.y<5.6) or (outside_room and not door)
			hall.get_node("Exhibit").visible = visible_inside
			hall.machine.visible = visible_inside
			hall.display.visible = visible_inside
	interior = closed
	if mask==last_mask: return
	last_mask = mask
	var n := 0
	var k := 0
	bit = 1
	for tile in city.tiles.values():
		if not tile.has_node("CanalTowers"): continue
		if mask & bit:
			var offset: Vector3 = tile.global_position-line.global_position
			n = _copy(skyline.multimesh,tile.get_node("CanalTowers").multimesh,offset,n)
			k = _copy(streets.multimesh,tile.get_node("CanalStreet").multimesh,offset,k)
		bit <<= 1
	skyline.multimesh.visible_instance_count = n
	streets.multimesh.visible_instance_count = k
