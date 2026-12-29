extends RefCounted
## R8 spatial lookup, 12 cm per cell. One index into the 32 most recent
## boot or wheel stamps, rather than scanning all footprints per pixel.
const MAX := 32
const SIDE := 128
const GRID := .12
const EXTENT := GRID*SIDE
const SPAN := EXTENT*.5
var stamp := PackedVector4Array() # world x/z, yaw, signed strength (negative = tyre)
var soles := PackedVector2Array() # +/- mirrored side and baked tread variant
var depths := PackedFloat32Array()
var last := 0
var next := 0
var origin := Vector2.INF
var field := Image.create_empty(SIDE,SIDE,false,Image.FORMAT_R8)
var texture := ImageTexture.create_from_image(field)
var dirty := true
var timer := 0.
var uploads := 0
var revision := -1
var targets: Array[ShaderMaterial] = []

func _init():
	stamp.resize(MAX)
	soles.resize(MAX)
	depths.resize(MAX)

func clear():
	targets.clear()
	stamp.fill(Vector4.ZERO)
	soles.fill(Vector2.ZERO)
	depths.fill(0.)
	next = 0
	last = 0
	dirty = true
	origin = Vector2.INF
	revision = -1

func contact(p: Vector2, heading: Vector2, strength: float, tyre := false, side := 1., boot := 0):
	if not p.is_finite() or not heading.is_finite() or heading.length_squared()<.001: return
	var depth := clampf(strength,.0,1.)
	if depth<=.001: return
	soles[next] = Vector2(signf(side),clampi(boot,0,1))
	depths[next] = depth
	stamp[next] = Vector4(p.x,p.y,heading.angle(),-depth if tyre else depth)
	next = (next+1)%MAX
	last = mini(MAX,last+1)
	dirty = true

func settle(air, dt: float):
	# Water-equivalent precipitation fills shallow tracks faster than a wheel rut.
	var amount: float = dt*(air.snow_mm_h/365.+air.melt_mm_h/224.+.0017)
	for i in last:
		if depths[i]<=0.: continue
		var sign_depth := signf(stamp[i].w)
		depths[i] = maxf(0.,depths[i]-amount*(.71 if sign_depth<0. else 1.))
		stamp[i].w = sign_depth*depths[i]
		if depths[i]<=0.: dirty = true

func raster(eye: Vector2):
	if not origin.is_finite() or (eye-origin-Vector2.ONE*SPAN).length_squared()>2.25:
		origin = eye.snapped(Vector2.ONE*GRID)-Vector2.ONE*SPAN
		dirty = true
	if not dirty: return
	field.fill(Color.BLACK)
	# Overwrite older cells at crossings. Zero is reserved for undisturbed snow.
	for j in last:
		var i := posmod(next-last+j,MAX)
		if depths[i]<=0.: continue
		var record := stamp[i]
		var centre := ((Vector2(record.x,record.y)-origin)/GRID).floor()
		var r := 2 if record.w>0. else 3
		if centre.x< -r or centre.y< -r or centre.x>=SIDE+r or centre.y>=SIDE+r: continue
		field.fill_rect(Rect2i(Vector2i(centre)-Vector2i.ONE*r,Vector2i.ONE*(2*r+1)).intersection(Rect2i(0,0,SIDE,SIDE)),Color((i+1.)/255.,0,0))
	texture.update(field)
	uploads += 1
	dirty = false

func publish(scene, air, eye: Vector2, dt: float):
	settle(air,dt)
	timer -= dt
	if timer>0. and not dirty: return
	timer = .15
	var city = scene.districts
	var key: int = city.tiles[city.center].get_instance_id()
	if revision!=key:
		revision = key
		targets.clear()
		targets.append(city.basic)
		for part in scene.get_node("WinterStreet").get_children():
			if part is MultiMeshInstance3D and part.material_override is ShaderMaterial:
				targets.append(part.material_override)
		for cell in city.tiles.values():
			var walk = cell.get_node_or_null("SnowWalk")
			if walk: targets.append(walk.material_override)
		dirty = true
	raster(eye)
	var window := Vector4(origin.x,origin.y,1./EXTENT,1.)
	var pack := Vector4(air.snow_cover,air.wetness,air.slush,air.ice)
	for material in targets:
		material.set_shader_parameter("local_press",texture)
		material.set_shader_parameter("press_window",window)
		material.set_shader_parameter("stamps",stamp)
		material.set_shader_parameter("soles",soles)
		material.set_shader_parameter("snow_pack",pack)
