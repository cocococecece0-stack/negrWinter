extends RefCounted
## Materials belong to this visit. Shared city batches, the procedural seed
## and all collision owners keep their identity across a fast-travel boundary.
var street := ShaderMaterial.new()
var podium := preload("res://native/aurelia_art/podium.gd").new()
var indoor: ShaderMaterial
var panels: ShaderMaterial
var lobby := ShaderMaterial.new()
var quay: ShaderMaterial
var curbs: ShaderMaterial
var wall := ShaderMaterial.new()
var previous_sky: Sky
var environment: Environment
var saved := {}
var sun_saved := {}
var sun: DirectionalLight3D

static func scan(mat: ShaderMaterial, slot: String, path: String):
	for channel in ["diff","nor_gl","arm"]:
		mat.set_shader_parameter(slot+"_"+channel,load("res://assets/"+path+"_"+channel+"_1k.jpg"))

static func facing(mat: ShaderMaterial, slot: String, source: String, surface: String):
	# Keep ORM, including the exact rainfall film inputs, on the original scan.
	for channel in ["diff","nor_gl","arm"]:
		var stem := "aurelia_art/"+source if channel=="arm" else "pbr_refinement/"+surface
		mat.set_shader_parameter(slot+"_"+channel,load("res://assets/"+stem+"_"+channel+"_1k.jpg"))

func setup(city):
	wall.shader = preload("res://native/aurelia_art/tower.gdshader")
	wall.set_shader_parameter("suites",load("res://assets/xinhai_facades/windows.png"))
	scan(wall,"brick","streets/factory_brick")
	scan(wall,"stone","streets/concrete_slab_wall_02")
	lobby.shader = preload("res://native/aurelia_art/lobby.gdshader")
	lobby.set_shader_parameter("suites",wall.get_shader_parameter("suites"))
	lobby.set_shader_parameter("display",load("res://assets/aurelia_art/display.png"))
	scan(lobby,"stone","streets/concrete_slab_wall_02")
	for ch in ["diff","nor_gl","arm"]:
		lobby.set_shader_parameter("alloy_"+ch,load("res://assets/"+("architecture/" if ch=="arm" else "")+"blue_metal_plate_"+ch+"_1k.jpg"))
	scan(lobby,"oak","streets/dark_wood")
	for ch in ["diff","nor_gl","arm"]:
		lobby.set_shader_parameter("fixture_"+ch,load("res://assets/aurelia_art/fixtures_"+ch+".png"))
	indoor = lobby.duplicate()
	indoor.set_shader_parameter("enclosed",true)
	panels = indoor.duplicate()
	panels.set_shader_parameter("panel",true)
	street.shader = preload("res://native/aurelia_art/avenue.gdshader")
	street.set_shader_parameter("parcels",ImageTexture.create_from_image(preload("res://native/aurelia_art/parcels.gd").survey()))
	wall.set_shader_parameter("parcels",street.get_shader_parameter("parcels"))
	var macro := "aurelia_art/asphalt_macro.png" if city.Visual.mobile() else "morozov_v3/road.png"
	street.set_shader_parameter("macro_asphalt",load("res://assets/"+macro))
	facing(street,"aggregate","asphalt_05","aggregate")
	scan(street,"masonry","streets/concrete_slab_wall_02")
	facing(street,"slab","concrete_pavement_02","flags")
	quay = street.duplicate()
	scan(quay,"slab","streets/stone_pavers")
	quay.set_shader_parameter("paver_span",2.)
	curbs = street.duplicate()
	curbs.set_shader_parameter("joinery",true)
	for ch in ["diff","nor_gl","arm"]:
		curbs.set_shader_parameter("fixture_"+ch,lobby.get_shader_parameter("fixture_"+ch))
	environment = city.scene.weather_environment.environment
	sun = city.scene.weather_sun
	previous_sky = environment.sky
	# Isolate the sky material as well as the radiance cubemap.
	var sky := Sky.new()
	sky.radiance_size = previous_sky.radiance_size
	sky.process_mode = previous_sky.process_mode
	sky.sky_material = previous_sky.sky_material.duplicate()
	environment.sky = sky
	for key in ["tonemap_mode","fog_sky_affect","fog_light_energy","glow_bloom","glow_intensity","tonemap_exposure","fog_mode","fog_density","fog_light_color","fog_sun_scatter","ambient_light_color","ambient_light_energy","fog_depth_begin","fog_depth_end","fog_depth_curve"]:
		saved[key] = environment.get(key)
	for key in ["shadow_bias","shadow_normal_bias","shadow_blur","light_specular","light_energy","light_color","rotation"]:
		sun_saved[key] = sun.get(key)

func release():
	if environment:
		environment.sky = previous_sky
		for key in saved: environment.set(key,saved[key])
	if is_instance_valid(sun):
		for key in sun_saved: sun.set(key,sun_saved[key])

var streets := preload("res://native/aurelia_art/street_batches.gd").new()

func watch(tile: Node, city, road: Array = [], buildings: Array = []):
	# Capture only the two original procedural batches, never venue panels.
	if not road.is_empty(): tile.set_meta("street_source",[road,buildings])
	tile.child_entered_tree.connect(_bind.bind(city))

func _bind(node: Node, city):
	if node is MeshInstance3D:
		podium.replace(node,city)
		return
	if not node is MultiMeshInstance3D: return
	if node.material_override==city.tower_material or node.material_override==city.masonry:
		node.material_override = wall
	elif node.material_override==city.basic:
		var p: Vector3 = node.get_parent().global_position
		node.material_override = quay if p.x>=8200. else street
	else: return
	var tile := node.get_parent()
	if not tile.has_meta("street_source"): return
	var source: Array = tile.get_meta("street_source")
	var shell: bool = node.material_override==wall
	streets.capture(node,city.Finish,source[int(shell)],shell)
	if shell: tile.remove_meta("street_source")

func weather(city, night: bool, rain: bool, noon: bool):
	var env := environment
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var dusk := not night and not noon and not rain
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12 if night else 1.01
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 26.
	env.fog_depth_end = 299. if rain else 393.
	env.fog_depth_curve = 1.09 if rain else 1.45
	env.fog_density = .68
	env.fog_sky_affect = .19 if night else .29
	env.fog_light_energy = .76 if night else .92
	env.fog_light_color = Color("26374d" if night else ("a4afb8" if rain else ("c8ab88" if dusk else "bdcdd9")))
	env.fog_sun_scatter = .083 if dusk else .018
	env.ambient_light_color = Color("627897" if night else "c4d1df")
	env.ambient_light_energy = .41 if night else (.56 if rain else .48)
	env.glow_bloom = .006
	env.glow_intensity = .34
	sun.light_color = Color("9fb4ce" if night else ("ffbe78" if dusk else ("c2d1db" if rain else "fff2e0")))
	sun.light_energy = .19 if night else (.59 if rain else (2.18 if dusk else 1.54))
	sun.shadow_bias = .026
	sun.shadow_normal_bias = .48
	sun.shadow_blur = 1.27
	sun.light_specular = .61 if rain else .8
	sky.sky_horizon_color = Color("19283b" if night else ("929fa9" if rain else ("efc698" if dusk else "b4cfdb")))
	sky.sky_top_color = Color("040b19" if night else ("394d60" if rain else "456c85"))
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.sky_top_color.darkened(.45)
	sky.sky_cover = load("res://assets/morozov_winter/overcast.png")
	sky.sky_cover_modulate = Color("1c2e46" if night else ("8393a3" if rain else ("d3bda1" if dusk else "9cb4c7")))
	var far: ShaderMaterial = city.chapter.skyline.distance_material
	far.set_shader_parameter("sun_direction",sun.global_basis.z)
	far.set_shader_parameter("sun_color",sun.light_color)
	far.set_shader_parameter("sky_color",sky.sky_horizon_color)
	# The archive and city-wide weather API still read the template horizon.
	for template in [city.tower_material,city.masonry]:
		template.set_shader_parameter("horizon",sky.sky_horizon_color)
		template.set_shader_parameter("zenith",sky.sky_top_color)
	wall.set_shader_parameter("zenith",sky.sky_top_color)
	for mat in [wall,street,curbs,lobby,quay]:
		mat.set_shader_parameter("night",float(night))
		mat.set_shader_parameter("wet",float(rain))
		mat.set_shader_parameter("horizon",sky.sky_horizon_color)
