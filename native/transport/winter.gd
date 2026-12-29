extends MeshInstance3D
## Authored +Z front, unlike the Cesium van. One draw plus near coach glass.
const Kit = preload("res://native/morozov_props/kit.gd")
var sound := preload("audio.gd").new()
var near: Mesh
var far: Mesh
var hull := AnimatableBody3D.new()
var window: MeshInstance3D
var shader := ShaderMaterial.new()
var coach := false
var odometer := 0.
var track := 0.
var half := 2.31
var radius := .32
var lateral := .749
var rear := 1.316

static func model(family: String, profile: String) -> Mesh:
	var source: Node = load("res://assets/transport/mobility/%s_%s.glb"%[family,profile]).instantiate()
	var shell := source as MeshInstance3D
	if not shell: shell = source.find_children("*","MeshInstance3D",true,false)[0]
	var resource := shell.mesh
	source.free()
	return resource

func build(bus: bool):
	coach = bus
	name = "CrewShuttle" if coach else "DistrictEstate"
	var family := "coach" if coach else "estate"
	near = model(family,"mobile" if Kit.Visual.mobile() else "pc")
	far = model(family,"mobile_far")
	mesh = far
	shader.shader = preload("winter.gdshader")
	shader.set_shader_parameter("enamel",load("res://assets/blue_metal_plate_diff_1k.jpg"))
	shader.set_shader_parameter("normal_gl",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	shader.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	shader.set_shader_parameter("coach",coach)
	material_override = shader
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	if coach:
		half = 3.68
		lateral = 1.029
		radius = .438
		rear = 1.945
		window = MeshInstance3D.new()
		window.mesh = Kit.mesh("windscreen")
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.17,.28,.32,.39)
		glass.roughness = .113
		glass.metallic = .18
		window.material_override = glass
		window.cast_shadow = SHADOW_CASTING_SETTING_OFF
		add_child(window)
	hull.sync_to_physics = false
	hull.collision_mask = 0
	add_child(hull)
	var body := preload("carriage.gd")
	var height := 2.92 if bus else 1.53
	body._box(hull,Vector3.UP*(height*.5+.085),Vector3(2.56 if coach else 1.88,height,half*2.))
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.13 if coach else 2.36,half*2.+.55)
	shadow.mesh = plane
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://native/aurelia_art/contact.gdshader")
	shadow.material_override = contact
	shadow.position.y = .033
	shadow.visibility_range_end = 30.
	shadow.cast_shadow = SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	sleep()

func assign(zone: int):
	shader.set_shader_parameter("paint",Color(Kit.ENAMELS[(zone+(0 if coach else 3))%8]))
	shader.set_shader_parameter("line_id",zone)
	track = 0.

func sleep():
	visible = false
	hull.collision_layer = 0
	sound.silence()

func advance(p: Vector3, eye: Vector3, step: float, speed: float, braking: bool, dt: float, climate, wet: bool):
	var d := p.distance_squared_to(eye)
	odometer = fposmod(odometer+step/radius,TAU)
	if d>=82.*82.:
		if visible: sleep()
		return
	visible = true
	position = p
	hull.collision_layer = int(d<23.*23.)
	var close := d<39.*39.
	if (mesh==near)!=close: mesh = near if close else far
	if coach: window.visible = close
	shader.set_shader_parameter("braking",float(braking))
	shader.set_shader_parameter("rain",float(wet))
	if not close:
		sound.silence()
		return
	shader.set_shader_parameter("roll",odometer)
	sound.road(self,speed,braking,wet,dt)
	track += step
	if d<64. and step>0. and track>=.39 and climate:
		track = fmod(track,.39)
		var z := global_basis.z
		var axle := global_position-z*rear
		for side in [-1.,1.]:
			climate.contact.wheel_contact(axle+global_basis.x*lateral*side,Vector2(z.x,z.z),.78 if braking else .53)
