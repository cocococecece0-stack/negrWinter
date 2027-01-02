extends MultiMeshInstance3D
## One local batch, one periodic surface query, no per-particle callbacks.
const Profile = preload("res://native/morozov_visual_profile.gd")
enum { SPLASH, POWDER, DRAIN, CLUMP, RIPPLE }
var ray := PhysicsRayQueryParameters3D.new()
var shader := ShaderMaterial.new()
var region := -1
var cursor := 0
var beat := 0
var clock := 0.
var last := -2.
var ground := 0.
var drip := 0.
var loose := 0.
var totals := Vector3i.ZERO
var exposed := false
var front:=Vector3(-1.,0.,0.)
var active:=true
var impacts:=0
var last_impact:=Vector3.INF

# Read-only visual sample from the existing renderer. Do not write to
# Climate's hydrology or its clock when inspecting a forecast.
func front_sample(rain:float,snow:float,gust:float,open:bool):
	front=Vector3(rain,snow,gust)
	active=open

func clear_impacts():
	multimesh.visible_instance_count=0
	cursor=0
	clock=0.
	last=-2.
	last_impact=Vector3.INF
	ground=0.
	drip=0.
	beat=0
	hide()


func attach(climate):
	name = "SurfaceSpray"
	climate.add_child(self)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = 36 if Profile.mobile() else 60
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3.ONE*-32.,Vector3.ONE*64.)
	shader.shader = preload("res://native/environment/spray.gdshader")
	material_override = shader
	ray.collision_mask = 1
	climate.contact.footfall.connect(_foot)
	hide()

func _send(at: Vector3, kind: int, power: float, count: int, drop_m := 0.):
	for j in count:
		var seed := fposmod(.31*beat+.61803399*cursor+.175*j,1.)
		multimesh.set_instance_transform(cursor,Transform3D(Basis.IDENTITY,at-global_position))
		multimesh.set_instance_custom_data(cursor,Color(clock,kind,drop_m if kind==DRAIN else seed,power))
		cursor = (cursor+1)%multimesh.instance_count
		if multimesh.visible_instance_count<multimesh.instance_count:
			multimesh.visible_instance_count += 1
	if kind<=DRAIN: totals[kind] += count
	last = clock
	show()

func _foot(kind: StringName, at: Vector3, power: float):
	if not active:return
	if kind==&"snow" and loose>.035:
		_send(at,POWDER,power*loose,4)
		if power>.54: _send(at,CLUMP,power*loose,3)
	elif kind in [&"water",&"wet"]:
		_send(at,SPLASH,power,5)

func update(climate, camera: Camera3D, dt: float):
	var eye := camera.global_position
	var air = climate.state
	if region!=air.region or eye.distance_squared_to(global_position)>324.:
		region = air.region
		global_position = eye
		clear_impacts()
	if not active or dt<=0.:return
	clock += dt
	exposed = not climate.canopy.blocked
	loose = smoothstep(.04,.5,air.snow_cover)*(1.-air.slush)*(1.-air.ice)
	ground -= dt
	drip -= dt
	var rain:float=front.x if front.x>=0. else air.rainfall
	var gust:float=front.z if front.x>=0. else air.gust
	var airborne:=loose*(smoothstep(.02,.52,front.y) if front.x>=0. else 1.)
	var runoff := maxf(rain,air.melt_mm_h*.044)
	if drip<=0. and runoff>.07 and not climate.indoors and climate.canopy.edge.is_finite():
		# Sweep once per pair of drops. Arrival is solved by the shader,
		# so a raised threshold or stair can intercept the stream as well.
		var outlet: Vector3 = climate.canopy.edge
		ray.from = outlet-Vector3.UP*.045
		ray.to = outlet-Vector3.UP*8.
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not floor_hit.is_empty() and floor_hit.normal.y>.56:
			var fall: float = outlet.y-floor_hit.position.y
			if fall>.22: _send(outlet,DRAIN,minf(1.,runoff),2,fall)
		drip = .35-.23*minf(1.,runoff)
	if ground<=0. and exposed and (rain>.095 or gust*airborne>.12):
		# Carry fractional time at both 30 and 60 Hz. Never repay a backlog.
		var interval:=.158-.088*rain
		ground=interval+maxf(-dt,ground)
		beat += 1
		var ahead := -camera.global_basis.z
		ahead.y = 0.
		var scatter := ahead.normalized().rotated(Vector3.UP,1.29*(fposmod(.618034*beat,1.)-.5))
		var sample := eye+scatter*(1.2+fposmod(.317*beat,1.)*4.8)
		if not climate.canopy.dry(sample):
			ray.from = sample+Vector3.UP*19.
			ray.to = sample-Vector3.UP*3.05
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.normal.y>.76 and hit.position.y<eye.y-.34:
				var at: Vector3 = hit.position
				# Canal rings have their own shader. Never splash on the bed.
				if region!=2 or absf(at.z)>10. or at.y>.05:
					if rain>.095:
						impacts+=1
						last_impact=at
						_send(at,SPLASH,rain,3)
						if hit.normal.y>.997 and (air.wetness>.32 or rain>.65):
							_send(at+Vector3.UP*.009,RIPPLE,rain,1)
					elif absf(at.y)<.31: _send(at,POWDER,gust*airborne,2)
	if visible:
		if clock-last>1.42: hide()
		else: shader.set_shader_parameter("local_seconds",clock)
