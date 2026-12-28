extends RefCounted
## One byte in the opaque shell tint carries the district, scan and finish.
## Keep the generator's lot dimensions, RNG stream and MultiMesh layout intact.
const North = preload("res://native/north/street.gd")
const ROOT := "res://assets/morozov/facades/"
enum Surface { PANEL, RED_BRICK, RENDER, SLAB, TILE, RIB, ZINC, BUFF }
const SURFACES := ["panel", "red_brick", "render", "slab", "tile", "rib", "zinc", "buff"]
# The order is also used by the coverage audit. Adjacent lots in a complete
# cell visit all four finishes. Partial cells at the port and airport rotate.
const DISTRICTS := [
	[[Surface.PANEL,"d1c5af"],[Surface.RENDER,"c0c3aa"],[Surface.BUFF,"cebaa0"],[Surface.TILE,"8daba9"]],
	[[Surface.RED_BRICK,"be7451"],[Surface.RENDER,"dbb688"],[Surface.BUFF,"c89460"],[Surface.RED_BRICK,"975642"]],
	[[Surface.RED_BRICK,"9b523a"],[Surface.SLAB,"a5a49c"],[Surface.RIB,"a34932"],[Surface.ZINC,"718588"]],
	[[Surface.SLAB,"9aa9a6"],[Surface.ZINC,"548691"],[Surface.RED_BRICK,"ad7259"],[Surface.RIB,"466370"]],
	[[Surface.BUFF,"ddc69e"],[Surface.TILE,"9cbcb1"],[Surface.PANEL,"d8d6bf"],[Surface.ZINC,"b6c8c5"]],
	[[Surface.TILE,"6692aa"],[Surface.ZINC,"90a6b6"],[Surface.TILE,"ced3d4"],[Surface.BUFF,"bdad94"]],
	[[Surface.RED_BRICK,"9b5b46"],[Surface.RIB,"9d4d32"],[Surface.SLAB,"b2a495"],[Surface.BUFF,"b18f65"]],
	[[Surface.ZINC,"a2b2ac"],[Surface.SLAB,"bdc4bb"],[Surface.RIB,"3c7274"],[Surface.ZINC,"6b8589"]],
]
var parts := preload("res://native/morozov_facades/parts.gd").new()
var trim: ShaderMaterial
var weather: Node
var plates := {}
var shells: Array[ShaderMaterial] = []
var pending_release := false

static func scheme(cell: Vector2i, pos: Vector3) -> int:
	var offset := int(pos.x>0.)+2*int(pos.z<0.)
	return (hash(cell)+offset)&3

static func finish(cell: Vector2i, pos: Vector3, district: int, tone: Color, omit: int, court: int) -> Color:
	var variant := scheme(cell,pos)
	if omit>=0:
		# Other three sides of PR51 buildings 14, 16 and 17.
		var surface: int = Surface.PANEL if cell.y==0 else Surface.RED_BRICK if pos.x<0. else Surface.RENDER
		var paint: Color = Color("acada0") if cell.y==0 else Color("ae654b") if pos.x<0. else Color("c4c7b9")
		return _encode(district,surface,variant,court,paint)
	var choice: Array = DISTRICTS[district][variant]
	var tint := Color(choice[1])
	# A bounded amount of the original RNG tint survives on each parcel.
	return _encode(district,choice[0],variant,court,tint.lerp(tone,.115))

static func _encode(district: int, substrate: int, variant: int, court: int, tint: Color) -> Color:
	# The high variant bit distinguishes reused scans (0/3 or 0/2) within
	# one row. The low bit follows the original courtyard entrance layout.
	var code := (district<<5)|(substrate<<2)|(variant&2)|court
	# Bias by less than half a byte to survive both truncation and rounding.
	tint.a = minf(1.,(code+.24)/255.)
	return tint

func rooms() -> TextureLayered:
	# Share the sixteen CC0 projections already shipped in the game.
	if not plates.has("room_sheet"):
		plates["room_sheet"] = load("res://assets/xinhai_facades/windows.png")
	return plates["room_sheet"]

func texture(stem: String) -> Texture2D:
	if not plates.has(stem):
		var path := ROOT+stem+".svg"
		if stem=="water_spots": path = "res://assets/north/water_spots.jpg"
		plates[stem] = North._plate(path)
	return plates[stem]

func bind(city):
	pending_release = false
	if not shells.is_empty(): return
	shells.assign([city.masonry,city.tower_material])
	trim = ShaderMaterial.new()
	trim.shader = preload("res://native/morozov_facades/trim.gdshader")
	var shared := preload("res://native/architecture_trim.tres")
	for key in ["plaster","plaster_n","plaster_arm","metal","metal_n","metal_arm"]:
		trim.set_shader_parameter(key,shared.get_shader_parameter(key))
	for pack in ["joinery","cladding"]:
		for channel in ["diffuse","nor_gl","arm"]:
			var key: String = pack+"_"+channel
			trim.set_shader_parameter(key,texture(key))
	for key in ["reflection","water_spots","room_sheet"]:
		trim.set_shader_parameter(key,rooms() if key=="room_sheet" else texture(key))
	weather = city.scene.get_node("Weather")
	weather.weather_changed.connect(_weather)
	_weather(weather.mode)
	plates["precast"] = load("res://assets/morozov_v3/cast.png")
	for mat in shells:
		mat.set_shader_parameter("precast",plates["precast"])
		for pack in ["masonry","cladding"]:
			for channel in ["diffuse","nor_gl","arm"]:
				var key: String = pack+"_"+channel
				mat.set_shader_parameter(key,texture(key))
		for key in ["joinery_diffuse","reflection","water_spots","bay_ao","room_sheet"]:
			mat.set_shader_parameter(key,rooms() if key=="room_sheet" else texture(key))

func _weather(mode: int):
	trim.set_shader_parameter("night",float(mode==1))

func assembled(m) -> ArrayMesh:
	var mesh: ArrayMesh = m.bake()
	mesh.surface_set_material(0,trim)
	return mesh

# A long jump clears mesh caches before the destination is known. A synchronous
# Morozov build cancels this release and reuses the already resident plates.
func release():
	if shells.is_empty() or pending_release: return
	pending_release = true
	_unbind_if_idle.call_deferred()

func _unbind_if_idle():
	if not pending_release: return
	pending_release = false
	for mat in shells:
		for key in plates:
			mat.set_shader_parameter(key,null)
	shells.clear()
	if is_instance_valid(weather) and weather.weather_changed.is_connected(_weather):
		weather.weather_changed.disconnect(_weather)
	weather = null
	trim = null
	parts.sources.clear()
	plates.clear()
