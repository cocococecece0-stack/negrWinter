extends Node3D
## Stream with the parent 100 m tile. Only the street-facing side is replaced.
const Kit = preload("res://native/architecture_mesh.gd")
const ROOT := "res://assets/north/"
var finishes: Array[ShaderMaterial] = []
var porch: OmniLight3D

static func side(body: Node3D, p: Vector3) -> int:
	# Face index in CityFronts' rotated corner, not a world cardinal.
	return side_at(body.position,p)

static func side_at(at: Vector3, p: Vector3) -> int:
	if at == Vector3.ZERO and p.x == -35. and p.z == 35.: return 0
	if at == Vector3(0,0,100) and p.z == -29. and absf(p.x)==29.:
		return 1 if p.x<0. else 0
	return -1

func _weather(mode: int):
	for mat in finishes:
		mat.set_shader_parameter("night",1. if mode==1 else 0.)
	porch.light_energy = 1.25 if mode==1 else .31

# Software Mesa otherwise expands BC7 in the fragment loop. Reuse a decoded
# plate across both tiles without pinning a district after streaming it out.
static var plates := {}
static func _plate(path: String) -> Texture2D:
	if plates.has(path):
		var cached = plates[path].get_ref()
		if cached: return cached
	var plate := preload("res://native/morozov_surface_detail.gd").vram_plate(path,"nor_gl" in path)
	# Drop unused channels from the software fallback, never recompress
	# or resize imported mobile plates.
	if plate is ImageTexture and path.get_file() in ["snow_02_arm.jpg","asphalt_snow_arm.jpg","water_spots.jpg"]:
		var pixels := plate.get_image()
		pixels.convert(Image.FORMAT_R8 if "spots" in path else Image.FORMAT_RG8)
		plate = ImageTexture.create_from_image(pixels)
	plates[path] = weakref(plate)
	return plate

static func _finish(brick: bool, steel: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/north/elevation.gdshader")
	var arch := "res://assets/architecture/"
	var base := "res://assets/"
	var city_brick := base+"environment/"
	mat.set_shader_parameter("slab",_plate(city_brick+"redbrick.jpg" if brick else base+"concrete_tile_facade_diff_1k.jpg"))
	mat.set_shader_parameter("slab_n",_plate(city_brick+"redbrick_normal.jpg" if brick else base+"concrete_tile_facade_nor_gl_1k.jpg"))
	mat.set_shader_parameter("slab_arm",_plate(arch+"brick_wall_006_arm_1k.jpg" if brick else ROOT+"concrete_tile_facade_arm.jpg"))
	mat.set_shader_parameter("metal",_plate(ROOT+"steel_diff.jpg" if steel else base+"blue_metal_plate_diff_1k.jpg"))
	mat.set_shader_parameter("metal_n",_plate(ROOT+"steel_nor_gl.jpg" if steel else base+"blue_metal_plate_nor_gl_1k.jpg"))
	mat.set_shader_parameter("metal_arm",_plate(ROOT+"steel_arm.png" if steel else arch+"blue_metal_plate_arm_1k.jpg"))
	mat.set_shader_parameter("render_map",_plate(base+"grey_plaster_diff_1k.jpg"))
	mat.set_shader_parameter("render_map_n",_plate(base+"grey_plaster_nor_gl_1k.jpg"))
	mat.set_shader_parameter("render_arm",_plate(arch+"grey_plaster_arm_1k.jpg"))
	mat.set_shader_parameter("water_spots",_plate(ROOT+"water_spots.jpg"))
	mat.set_shader_parameter("room_sheet",load("res://assets/xinhai_facades/windows.png"))
	mat.set_shader_parameter("steel",steel)
	return mat

func build(body: Node3D, p: Vector3, size: Vector3, mobile: bool):
	var first := body.position.z==0.
	var west := p.x<0.
	var number := "14" if first else "16" if west else "17"
	var style := "Panel" if first else "Brick" if west else "Loggia"
	name = "Severny"+number
	body.add_child(self)
	position = Vector3(p.x-signf(p.x)*size.x*.5,-.09,p.z)
	rotation.y = -signf(p.x)*PI*.5
	# Thin decorative skin and projecting vestibule. These three shapes
	# belong to the static block, never to a destructible or an active entry.
	var city = body.get_parent()
	city._solid(body,position+transform.basis*Vector3(0,1.34,.15),Vector3(.30,2.68,size.z))
	# Match the closed double leaf, rails and landing in north_block.py.
	# A ramp replaces the three 13 cm risers for the walking capsule.
	for x in [-1.12,1.12]:
		city._solid(body,position+transform.basis*Vector3(x,1.34,.50),Vector3(.88,2.68,.28))
		city._solid(body,position+transform.basis*Vector3(x, .77,1.33),Vector3(.99,1.12,.09))
	city._solid(body,position+transform.basis*Vector3(0,1.43,.315),Vector3(.17,2.15,1.77))
	city._solid(body,position+transform.basis*Vector3(0,.19,.83),Vector3(1.,.38,2.4))
	city._solid(body,position+transform.basis*Vector3(0,2.74,.95),Vector3(1.91,.24,2.85))
	var ramp:=CollisionShape3D.new()
	var slab:=BoxShape3D.new()
	slab.size=Vector3(2.37,.10,.87)
	ramp.shape=slab
	ramp.transform=transform*Transform3D(Basis(Vector3.RIGHT,.46),Vector3(0,.162,1.69))
	body.add_child(ramp)
	finishes.append(_finish(style=="Brick",false))
	if first: finishes.append(_finish(false,true))
	for profile in ["mobile" if mobile else "pc","mobile_far"]:
		var model: Node3D = load(ROOT+profile+".glb").instantiate()
		var far: bool = profile=="mobile_far"
		var part: MeshInstance3D = model.find_child(style,true,false)
		var node := Kit.place(self,part.mesh,"SkinFar" if far else "Skin",108. if far else 37.)
		node.visibility_range_begin = 37. if far else 0.
		node.visibility_range_end_margin = 0.
		node.material_override = finishes[0]
		if not far and not mobile: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if first and not far:
			var panel: MeshInstance3D = model.find_child("Shelter",true,false)
			var wing := Kit.place(body,panel.mesh,"M10",59.)
			wing.material_override = finishes[1]
			wing.transform = Transform3D(Basis(Vector3.UP,PI),Vector3(-12,0,29.84))
			_station_signs(wing)
		model.free()
	var sign := Kit.new()
	# Attach the notice board to the side facing the entrance camera.
	sign.box(Vector3(-1.64,1.35,.35),Vector3(.62,.76,.071),Color("334449"),Kit.METAL)
	for k in 3:
		sign.box(Vector3(-1.82+.18*k,1.49-.035*k,.393),Vector3(.154,.32,.015),Color("e4e0cd") if k!=1 else Color("96b3b2"),Kit.PAINT)
		for line in 4:
			sign.box(Vector3(-1.82+.18*k,1.56-.035*k-.041*line,.405),Vector3(.109,.009,.009),Color("495154"),Kit.PAINT)
	sign.box(Vector3(-1.57,2.03,.35),Vector3(.49,.38,.068),Color("223953"),Kit.PAINT)
	sign.lettering(number,Vector3(-1.57,2.03,.391),.39,.27,Color.WHITE,Kit.PAINT)
	Kit.place(self,sign.bake(),"Address",25.)
	porch = OmniLight3D.new()
	porch.light_color = Color("ffd2a0")
	porch.position = Vector3(0,2.42,1.23)
	porch.omni_range = 3.64
	porch.distance_fade_enabled = true
	porch.distance_fade_begin = 19.
	porch.distance_fade_length = 6.
	add_child(porch)
	var weather = body.get_parent().scene.get_node("Weather")
	weather.weather_changed.connect(_weather)
	_weather(weather.mode)
	if west:
		_walk(body,first)
		preload("res://native/north/planting.gd").place(body,first)

static func _station_signs(wing: Node3D):
	var m := Kit.new()
	m.lettering("СЕВЕРНЫЙ",Vector3(0,3.28,3.444),4.96,.31,Color("ffffef"),Kit.PAINT)
	m.lettering("М 10",Vector3(-1.41,2.48,3.16),1.37,.26,Color.WHITE,Kit.PAINT)
	m.box(Vector3(1.4,2.02,3.113),Vector3(1.1,1.35,.092),Color("224574"),Kit.PAINT)
	m.box(Vector3(1.4,2.11,3.167),Vector3(.92,.93,.04),Color.WHITE,Kit.PAINT)
	# Enamel bus pictogram, opaque and readable in silhouette.
	var ink := Color("1e2630")
	m.box(Vector3(1.4,2.09,3.197),Vector3(.59,.59,.022),ink)
	m.box(Vector3(1.4,2.17,3.214),Vector3(.49,.26,.018),Color.WHITE)
	for x in [1.21,1.59]:
		m.box(Vector3(x,1.76,3.204),Vector3(.12,.15,.027),ink)
		m.box(Vector3(x,1.9,3.219),Vector3(.074,.066,.029),Color.WHITE)
	Kit.place(wing,m.bake(),"Route",34.)

static func _walk(body: Node3D, first: bool):
	var mat := preload("res://native/morozov_walk_surface.gd").new(body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := 0
	for side in [-1.,1.]:
		if first:
			origin = _strip(st,origin,side,21,50,24.71 if side<0. else 23.67,0.)
		else:
			origin = _strip(st,origin,side,50,93,17.27 if side<0. else 18.63,100.)
			origin = _strip(st,origin,side,107,121,17.5,100.)
	st.generate_normals()
	st.generate_tangents()
	var walk := Kit.place(body,st.commit(),"SnowWalk",98.)
	walk.material_override = mat

static func _strip(st: SurfaceTool, origin: int, side: float, start: int, end: int, edge: float, offset: float) -> int:
	var xs := [6.58,6.94,7.24,7.55,7.94,8.44,10.,11.8,14.,edge-1.,edge]
	for z in range(start,end+1):
		for j in xs.size():
			var x: float = xs[j]
			var bank := maxf(0.,1.-absf(x-7.67)*1.63)
			var base := maxf(0.,1.-absf(x-edge)*.93)
			var ridges := .68+.21*cos(z*1.69)+.11*sin(z*3.13+x)
			var path := minf(absf(z-35.),absf(z-71.))
			var fade := smoothstep(0.,2.,minf(z-start,end-z))
			var h := (bank*.34+base*.26)*ridges*smoothstep(1.6,2.9,path)*fade
			var shade := 1.-.34*base-.16*bank
			# A broken lip of ploughed slush. Taper into the existing lane,
			# leaving the crossing, painted stops and wheel tracks exposed.
			if j==0:
				x += .24*sin(z*1.43)+.08*sin(z*3.1)
				h = -.023
			elif j==1:
				h = .041*bank+.062*fade*ridges*smoothstep(2.6,4.7,path)
			if j<3 and path<3.24: h = -.041
			st.set_color(Color(shade,shade,shade))
			st.set_uv(Vector2(side*x,z))
			st.add_vertex(Vector3(side*x,-.061+h,z-offset))
			if z>start and j:
				var k := origin+(z-start)*xs.size()+j
				var a := k-xs.size()
				var b := k-1
				for index in ([k,a,b,b,a,a-1] if side<0. else [k,b,a,b,a-1,a]):
					st.add_index(index)
	return origin+(end-start+1)*xs.size()
