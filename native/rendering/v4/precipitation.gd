extends MultiMeshInstance3D
## One shared, world-aligned lattice. No per-drop nodes, readbacks or TIME.
## Particle motion integrates the active front only, never the game clock.
const SHADER=preload("precipitation.gdshader")
var capacity:=0
var drops:=Vector3.ZERO
var bearing:=Vector3.ZERO
var turbulence:=0.
var release:=0.
var suspended:=false
var previous:=Vector3.INF
var ground:=Vector4.ZERO
var probe_delay:=0.
var probe:=PhysicsRayQueryParameters3D.new()
var softness:=0.
var travel:=Vector3.ZERO
var ceiling:=false
var query_count:=0
var handheld:=false
var default_grade:=0
var last_grade:=-1
const Options=preload("res://native/interface/options.gd")
const Profile=preload("res://native/morozov_visual_profile.gd")
const Quality=preload("res://native/quality.gd")

func build(ultra:bool):
	name="Windborne"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	capacity=3456 if ultra else 1792
	handheld=not ultra and Profile.mobile()
	if handheld:default_grade=Profile.selected()
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=QuadMesh.new()
	mesh.instance_count=capacity
	mesh.custom_aabb=AABB(Vector3(-80,-45,-80),Vector3(160,90,160))
	# Interleave the four distance bands so reducing visible count does
	# not remove the close or the background layer in a light shower.
	var random:=RandomNumberGenerator.new()
	random.seed=401119
	# One server upload instead of two calls per drop at each world entry.
	# Twelve floats (3x4 identity), then four custom floats. Preserve seed order.
	var stream:=PackedFloat32Array()
	stream.resize(capacity*16)
	for j in capacity:
		var base:=j*16
		stream[base]=1.
		stream[base+5]=1.
		stream[base+10]=1.
		stream[base+12]=random.randf()
		stream[base+13]=random.randf()
		stream[base+14]=random.randf()
		stream[base+15]=float(j%16)+random.randf()*.997
	mesh.buffer=stream
	mesh.visible_instance_count=0
	multimesh=mesh
	var mat:=ShaderMaterial.new()
	mat.shader=SHADER
	mat.set_shader_parameter("sampling",.80 if ultra else 1.)
	material_override=mat
	probe.collision_mask=1
	hide()
	set_physics_process(false)

func clear_field():
	hide()
	set_physics_process(false)
	multimesh.visible_instance_count=0
	previous=Vector3.INF
	probe_delay=0.
	ground=Vector4.ZERO
	release=0.
	softness=0.
	suspended=false
	travel=Vector3.ZERO

func _physics_process(dt:float):
	# A local tangent supports the splash skirt and drift at the road.
	# Nothing spawns on an assumed y=0 plane over the chasm or in flight.
	probe_delay-=dt
	if not visible or probe_delay>0.:return
	probe_delay=.13
	probe.from=global_position
	probe.to=probe.from+Vector3.DOWN*5.4
	var hit:=get_world_3d().direct_space_state.intersect_ray(probe)
	query_count+=1
	ground=Vector4.ZERO
	if not hit.is_empty() and hit.normal.y>.81:
		var n:Vector3=hit.normal
		ground=Vector4(n.x,n.y,n.z,-n.dot(hit.position))

func sync(d,cam:Camera3D,dt:float,enabled:bool):
	var m:Dictionary=d.light.mix_state
	var rain:float=m.air.y
	var snow:float=m.air.z
	var amount:float=maxf(rain,snow)*(1.-smoothstep(.02,.91,m.above))
	var car=d.library.car
	var aboard:bool=is_instance_valid(car) and car.is_inside_tree() and car.occupied
	var cabin:bool=aboard and car.cockpit
	ceiling=(aboard and car.coach.covered) or (d.climate!=null and (d.climate.canopy.blocked or d.climate.indoors))
	# Enclosed train/room views retain the existing exterior-window
	# emitter. A car uses a conservative exclusion radius outside its glass.
	if not enabled or amount<.014 or ceiling or m.under>.2:
		if visible:clear_field()
		return
	var eye:=cam.global_position
	if eye.distance_squared_to(previous)>3600.:
		clear_field()
		previous=eye
	if not visible:
		show()
		set_physics_process(true)
	global_position=eye
	var closed:bool=d.fx.hold
	if not d.photo.token and not get_tree().paused:
		var step:=clampf(dt,.0,.10)
		if step>.0:travel=travel.lerp((eye-previous)/step,1.-exp(-step*11.))
		if suspended and not closed:release=1.
		var lift:=smoothstep(.36,.91,release)
		release=maxf(0.,release-step)
		softness=move_toward(softness,float(closed),step*5.)
		if not closed:
			turbulence+=step
			var draft:Vector2=d.light.wind
			var speed:=lerpf(10.+7.*rain,1.18+1.67*snow,snow/maxf(.001,rain+snow))
			bearing=Vector3(draft.x,0.,draft.y)*lerpf(.72,.89,snow)*(1.+.22*m.gust)
			bearing.y=lerpf(-speed,3.6,lift)
			bearing*=smoothstep(.0,.127,1.-release)
			drops+=bearing*step
	previous=eye
	suspended=closed
	var mat:ShaderMaterial=material_override
	var grade:int=Options.values.quality if handheld else Quality.ULTRA
	if grade<0:grade=default_grade
	if grade!=last_grade:
		# Keep individual near drops. Limit the screen area of transparent
		# distant sprays, not the reach of the storm or the world camera.
		mat.set_shader_parameter("footprint",1. if grade==Quality.ULTRA else (.72 if grade==Quality.FAST else .84))
		last_grade=grade
	var budget:=capacity if grade!=Quality.FAST else 3*capacity/4
	var count:=16*ceili(float(budget/16)*(.11+.89*smoothstep(.0,.98,amount)))
	if multimesh.visible_instance_count!=count:multimesh.visible_instance_count=count
	var glazing:float=(1.-smoothstep(-2.4,.6,m.temp))*rain*(1.-smoothstep(.10,.36,snow))
	mat.set_shader_parameter("glazing",glazing)
	mat.set_shader_parameter("air",Vector4(rain,snow,amount,m.gust))
	mat.set_shader_parameter("phase",Vector4(drops.x,drops.y,drops.z,turbulence))
	mat.set_shader_parameter("velocity",bearing-travel.limit_length(42.))
	mat.set_shader_parameter("ground",ground)
	mat.set_shader_parameter("frame",Vector4(3.35 if cabin else (.98 if aboard else .46),softness,release,m.hail))
	mat.set_shader_parameter("tint",m.ambient)
	mat.set_shader_parameter("sky",Vector4(m.phase,m.pulse*(.07 if d.muted else 1.),m.gold,m.above))
	mat.set_shader_parameter("lamps",d.library.sockets)
	mat.set_shader_parameter("colours",d.library.spectra)
