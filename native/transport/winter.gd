extends MeshInstance3D
## District routes use +Z front. The fleet shader rotates the imported -Z vehicles.
const Street=preload("garage/street.gd")
var vehicle_model: Street
const Kit = preload("res://native/morozov_props/kit.gd")
var sound := preload("audio.gd").new()
var near: Mesh
var far: Mesh
var hull := AnimatableBody3D.new()
var shader := ShaderMaterial.new()
var coach := false
var odometer := 0.
var track := 0.
const Contact = preload("suspension.gd")
var spray: Contact.Wake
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
	if coach: half=3.68
	cast_shadow=SHADOW_CASTING_SETTING_OFF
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
	var key: String="coach" if coach else Street.Winter[zone]
	var paint:=Color(Kit.ENAMELS[(zone+(0 if coach else 3))%8])
	if not vehicle_model or vehicle_model.key!=key:
		vehicle_model=Street.new(key,Kit.Visual.mobile(),paint,half*2.,true)
		near=vehicle_model.near
		far=vehicle_model.far
		shader=vehicle_model.finish
		shader.set_shader_parameter("snow",1.)
		material_override=shader
		mesh=far
		radius=vehicle_model.radius
		rear=vehicle_model.rear
		lateral=vehicle_model.track
		custom_aabb=AABB(Vector3(-vehicle_model.dimensions.x*.5,0,-half),vehicle_model.dimensions).grow(.24)
		var collider:=hull.get_child(0) as CollisionShape3D
		collider.shape.size=Vector3(minf(vehicle_model.dimensions.x,2.56 if coach else 2.12),vehicle_model.dimensions.y,vehicle_model.dimensions.z)
		collider.position.y=vehicle_model.dimensions.y*.5
	shader.set_shader_parameter("paint",paint)

func sleep():
	if spray: spray.clear_marks()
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
			var at: Vector3 = axle+global_basis.x*lateral*side
			var profile: Vector4 = climate.contact.surface_profile(at)
			climate.contact.wheel_contact(at,Vector2(z.x,z.z),.78 if braking else .53)
			if speed>1. and profile.x+profile.y>.12 and profile.z<.77:
				if not spray:
					spray = Contact.Wake.new()
					spray.fx.set_shader_parameter("spray_only",true)
					add_child(spray)
				at.y += .022
				spray.stamp(at,z,-side,profile.x,clampf(speed*.098+(.21 if braking else 0.),.2,1.))
