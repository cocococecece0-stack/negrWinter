extends Node
## All resources and per-frame work belong to a single Xinhai visit.
const Scan = preload("res://native/street_finish.gd")
const Film = preload("res://native/xinhai_surfaces/rain_film.gd")
const Grid = preload("res://native/xinhai_surfaces/water_grid.gd")
const Quality = preload("res://native/quality.gd")
const Edges = preload("res://native/xinhai_surfaces/street_edges.gd")
var edges: Edges
var film: Film
var grid: Grid
var city

static func water_shader(fast: bool, renderer: String, msaa: int) -> Shader:
	if fast or renderer == "gl_compatibility":
		return preload("res://native/xinhai_surfaces/water_fast.gdshader")
	if renderer == "mobile" and msaa == Viewport.MSAA_2X:
		# Some Mobile drivers expose a clear depth copy with 2x MSAA.
		# Avoid the unresolved depth tap and all marching on this path.
		return preload("res://native/xinhai_surfaces/water_mobile.gdshader")
	return preload("res://native/xinhai_canal.gdshader")

static func bind_ground(material: ShaderMaterial, soil: bool = true):
	Scan.bind(material,"cast_stone","concrete_slab_wall_02")
	if not soil:
		return
	var path := "res://assets/environment/forest_ground"
	material.set_shader_parameter("soil",load(path+".jpg"))
	material.set_shader_parameter("soil_n",load(path+"_normal.jpg"))
	material.set_shader_parameter("soil_r",load(path+"_rough.jpg"))

func _ready():
	process_priority = 1
	var quality: int = city.Visual.selected()
	var mobile: bool = city.Visual.mobile()
	var renderer := RenderingServer.get_current_rendering_method()
	var fast := quality == Quality.FAST or renderer == "gl_compatibility"
	var detailed := not mobile and quality == Quality.ULTRA and renderer == "forward_plus"
	var paving: ShaderMaterial = city.line.view.paving
	bind_ground(paving, not fast)
	var library = preload("res://assets/pbr_library/catalog.gd")
	paving.set_shader_parameter("aggregate_arm",load(library.path("aggregate",2)))
	paving.set_shader_parameter("economy",fast)
	var water: ShaderMaterial = city.canal.water
	water.shader = water_shader(fast,renderer,get_viewport().msaa_3d)
	water.set_shader_parameter("full_detail", detailed)
	if not fast:
		edges = Edges.new()
		add_child(edges)
		edges.setup(paving,detailed)
	if not fast and not city.scene.weather_environment.environment.ssr_enabled:
		film = Film.new()
		add_child(film)
	grid = Grid.new(water, 2. if fast else (.5 if detailed else 1.))
	# First process follows the synchronous stream done by travel().

func _process(_delta: float):
	var camera := get_viewport().get_camera_3d()
	if camera:
		grid.update(city, camera.global_position)
		if edges:
			edges.visible = not city.line.view.interior
			edges.follow(camera.global_position-Vector3(12000,0,0),city.line.sky.mode==3)
		if film:
			film.follow(camera.global_position,city.line.sky.mode==3)
