extends RefCounted
## The distant ring has exactly the same box transforms as the close tiles.
## Repack only when the frustum crosses a tile or an HLOD boundary.
var paving := ShaderMaterial.new()
var trim: ShaderMaterial
const Scan = preload("res://native/street_finish.gd")
var skyline := MultiMeshInstance3D.new()
var streets := MultiMeshInstance3D.new()
var last_view := Transform3D.IDENTITY
var last_projection := Projection.IDENTITY
var previous := Vector2i(-999,-999)
var last_mask := -1
var interior := false
var last_sky := -1

static func _mask(path: String) -> Texture2D:
	var texture := load(path) as Texture2D
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	if "llvmpipe" in gpu or "softpipe" in gpu or "swiftshader" in gpu:
		# On software rasterizers only, avoid decoding BC7 at each tap.
		# Both plates contain linear scalar data. Preserve all mip levels.
		var pixels := texture.get_image()
		if pixels and pixels.is_compressed() and pixels.decompress()==OK:
			pixels.convert(Image.FORMAT_R8)
			return ImageTexture.create_from_image(pixels)
	return texture

func setup(line):
	paving.shader = preload("res://native/xinhai_paving.gdshader")
	# The active line owns the shared material while its platforms and
	# boats stream. A runtime load lets the last tile release the timber.
	trim = load("res://native/xinhai_trim.tres")
	Scan.bind(trim,"timber","dark_wood")
	var ultra: bool = not line.city.Visual.mobile() and line.city.Visual.selected()==2
	trim.set_shader_parameter("inlay",load("res://assets/xinhai/river_inlay_4k.png" if ultra else "res://assets/xinhai/river_inlay_1k.png"))
	trim.set_shader_parameter("rooms",_mask("res://assets/xinhai/lock_rooms_4k.png" if ultra else "res://assets/xinhai/lock_rooms_1k.png"))
	trim.set_shader_parameter("formwork",_mask("res://assets/xinhai/lock_cast_4k.png" if ultra else "res://assets/xinhai/lock_cast_1k.png"))
	# The 3 m brick set is already resident for the district manager.
	# Keep it shared rather than allocating a second 3-map kit for plinths.
	for suffix in ["","_n","_arm"]:
		trim.set_shader_parameter("brick"+suffix,line.city.masonry.get_shader_parameter("wall"+suffix))
	line.city.canal.water.set_shader_parameter("full_detail",ultra)
	Scan.bind(paving,"cement","stone_pavers")
	for key in ["asphalt","asphalt_n","asphalt_r","metal","metal_n","metal_arm"]:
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

# Keep the full imported LOD chain and one shared draw batch. This row
# casts no shadows. Cull it only if every individual fixture is outside.
static func lights_in_view(planes: Array[Plane], origin: Vector3, bounds: Array[AABB]) -> bool:
	for box in bounds:
		if not outside(planes,origin+box.get_center(),box.size*.5): return true
	return bounds.is_empty()

# Prepare immutable instance data when streaming, never read MultiMesh back
# from the rendering thread while the camera pans. Each cell owns its buffers.
func store_cell(body: StaticBody3D, street: Array, towers: Array):
	var offset := body.position-Vector3(12000.,0.,0.)
	for key in ["distant_street","distant_towers"]:
		var road: bool = key=="distant_street"
		var data := PackedFloat32Array()
		for item in (street if road else towers):
			var p: Vector3 = item[0]+offset
			var size: Vector3 = item[1]
			var c: Color = item[2]
			data.append_array(PackedFloat32Array([
				size.x,0,0,p.x, 0,size.y,0,p.y, 0,0,size.z,p.z, c.r,c.g,c.b,c.a]))
			if road: data.append_array(PackedFloat32Array([float(item[3])*.25,0,0,1]))
		body.set_meta(key,data)

static func _upload(mm: MultiMesh, data: PackedFloat32Array, stride: int):
	var count := data.size()/stride
	if count>mm.instance_count: mm.instance_count = count
	if count:
		data.resize(mm.instance_count*stride)
		mm.buffer = data
	mm.visible_instance_count = count

# No new nodes or GPU readback on a camera turn. The imported cafe
# meshes do not cast shadows. Pack the existing five slots on mask changes.
static func _cafe(tile: Node3D, planes: Array[Plane], center: Vector3):
	var bounds: Array = tile.get_meta("cafe_bounds")
	var mask := 0
	for j in bounds.size():
		var box: AABB = bounds[j]
		if not outside(planes,center+box.get_center(),box.size*.5+Vector3.ONE*.25):
			mask |= 1<<j
	if mask==tile.get_meta("cafe_mask"): return
	tile.set_meta("cafe_mask",mask)
	for batch in tile.get_meta("cafe_batches"):
		var mm: MultiMesh = batch[0]
		var count := 0
		for j in bounds.size():
			if mask & (1<<j):
				mm.set_instance_transform(count,batch[1][j])
				count += 1
		mm.visible_instance_count = count

func update(line, camera: Camera3D):
	var city = line.city
	var view := camera.get_camera_transform()
	var projection := camera.get_camera_projection()
	if previous==city.center and view==last_view and projection==last_projection and last_sky==line.sky.mode: return
	last_sky = line.sky.mode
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
		var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if far or closed or tile.has_meta("bund") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if batch.cast_shadow!=mode: batch.cast_shadow = mode
		var street := tile.get_node("CanalStreet") as MultiMeshInstance3D
		street.visible = not far and (not closed or tile==room)
		if streamed: street.material_override = paving
		if streamed or interior!=closed:
			for part in tile.get_meta("outside"):
				part.visible = not closed
		if tile.has_meta("bund"):
			if not far and not closed: _cafe(tile,planes,center)
			for lamp in tile.get_meta("market_lamps"):
				lamp.visible = last_sky==1 and not closed and not far
			for house in tile.get_meta("bund"):
				house.visible = not far and not closed
				if house.visible and house.has_meta("walls"):
					# Recesses sit behind a solid perimeter. Leave a full
					# metre for returns at corners. Never cull projections.
					var eye_local: Vector3 = house.global_transform.affine_inverse()*eye
					var walls: Array = house.get_meta("walls")
					walls[0].visible = not perspective or eye_local.x>12.
					walls[1].visible = not perspective or eye_local.z< -9.
					walls[2].visible = not perspective or eye_local.x< -12.
		var row := tile.get_node_or_null("LockLights") as MultiMeshInstance3D
		if row:
			row.visible = not closed and lights_in_view(planes,center,city.canal.roofs.quay.lamp_bounds)
		var hall = tile.get_node_or_null("Port")
		if hall:
			var local: Vector3 = eye-hall.global_position
			var outside_room: bool = local.z*hall.bank<24.6
			var door := outside(planes,hall.global_position+Vector3(0,2,25.*hall.bank),Vector3(2.15,2.2,.4))
			var visible_inside: bool = not perspective or (not outside_room and absf(local.x)<13.2 and local.z*hall.bank<45.2 and local.y<5.6) or (outside_room and not door)
			hall.get_node("Exhibit").visible = visible_inside
			hall.get_node("InteriorLights").visible = visible_inside
			hall.get_node("FerryScreens").visible = not closed
			hall.get_node("WaitingRooms").visible = not closed
			hall.machine.visible = visible_inside
			hall.display.visible = visible_inside
	interior = closed
	if mask==last_mask: return
	last_mask = mask
	var high := PackedFloat32Array()
	var low := PackedFloat32Array()
	bit = 1
	for tile in city.tiles.values():
		if not tile.has_node("CanalTowers"): continue
		if mask & bit:
			high.append_array(tile.get_meta("distant_towers"))
			low.append_array(tile.get_meta("distant_street"))
		bit <<= 1
	_upload(skyline.multimesh,high,16)
	_upload(streets.multimesh,low,20)
