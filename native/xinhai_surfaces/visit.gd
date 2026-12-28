extends Node
## All resources and per-frame work belong to a single Xinhai visit.
const Scan = preload("res://native/street_finish.gd")
const Film = preload("res://native/xinhai_surfaces/rain_film.gd")
const Grid = preload("res://native/xinhai_surfaces/water_grid.gd")
const Quality = preload("res://native/quality.gd")
const DEMO := "res://native/morozov_destructible_demo.tscn"
var film: Film
var grid: Grid
var city

# The garden water builder is preloaded with the district scene. Observe
# that scene's Districts child only. No autoload, node_added scan or change
# to the shared world, scene files, transit and district manager.
static func register():
	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.root or Engine.is_editor_hint():
		return
	if not tree.root.child_entered_tree.is_connected(_scene_entered):
		tree.root.child_entered_tree.connect(_scene_entered)
	for scene in tree.root.get_children():
		_scene_entered(scene)

static func _scene_entered(scene: Node):
	if scene.scene_file_path != DEMO:
		return
	if scene.is_node_ready():
		_watch(scene)
	else:
		scene.ready.connect(_watch.bind(scene), CONNECT_ONE_SHOT)

static func _watch(scene: Node):
	var districts := scene.get_node_or_null("Districts")
	if not districts or districts.child_entered_tree.is_connected(_district_child):
		return
	districts.child_entered_tree.connect(_district_child)
	var line := districts.get_node_or_null("CanalExpress")
	if line:
		_district_child(line)

static func _district_child(child: Node):
	if child.name == &"CanalExpress":
		# Districts.travel() sets up the materials after adding this node.
		_mount.call_deferred(child)

static func _mount(line: Node):
	if not is_instance_valid(line) or not line.is_inside_tree() or line.has_node("Surfaces"):
		return
	var visit := new()
	visit.name = "Surfaces"
	visit.city = line.get_parent()
	line.add_child(visit)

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
	paving.set_shader_parameter("economy",fast)
	var water: ShaderMaterial = city.canal.water
	water.shader = water_shader(fast,renderer,get_viewport().msaa_3d)
	water.set_shader_parameter("full_detail", detailed)
	if not fast and not city.scene.weather_environment.environment.ssr_enabled:
		film = Film.new()
		add_child(film)
	grid = Grid.new(water, 2. if fast else (.5 if detailed else 1.))
	_process(0.)

func _process(_delta: float):
	var camera := get_viewport().get_camera_3d()
	if camera:
		grid.update(city, camera.global_position)
		if film:
			film.follow(camera.global_position,city.line.sky.mode==3)
