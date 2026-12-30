extends MeshInstance3D
## One visual delivery on the through lane at the mill. Local traffic uses
## the cross street at z=0. Never claim an interaction, hull or save ID.
const Service=preload("res://native/transport/service.gd")
var near: Mesh
var far: Mesh
var paint:=ShaderMaterial.new()
var speed:=0.
var roll:=0.
var dwell:=0.
var stop:=0
var probe:=PhysicsShapeQueryParameters3D.new()
const HALTS=[91.,155.,314.]

func _ready():
	var source:=Service.new()
	near=source._load("mobile")
	far=source._load("mobile_far")
	source.free()
	mesh=far
	paint.shader=preload("res://native/transport/service.gdshader")
	paint.set_shader_parameter("panel",load("res://assets/transport/service.png"))
	paint.set_shader_parameter("grain",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	paint.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	paint.set_shader_parameter("paint",Color("6d7562"))
	paint.set_shader_parameter("snow",.76)
	material_override=paint
	rotation.y=PI
	position=Vector3(1996.85,-.085,22.)
	visibility_range_end=137.
	var box:=BoxShape3D.new()
	box.size=Vector3(2.54,1.81,7.8)
	probe.shape=box
	var patch:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2.82,5.47)
	patch.mesh=plane
	var shadow:=ShaderMaterial.new()
	shadow.shader=preload("res://native/aurelia_art/contact.gdshader")
	patch.material_override=shadow
	patch.position.y=.033
	patch.visibility_range_end=52.
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)

func off_stage(eye:Vector3)->bool:
	if eye.distance_to(global_position)<142.: return false
	var start:=Vector3(1996.85,0,22)
	if eye.distance_to(start)>142.: return true
	var cam:=get_viewport().get_camera_3d()
	if not cam or eye.distance_to(start)<22.: return false
	for dz in [-3.,3.]:
		for dx in [-1.6,1.6]:
			for dy in [0.,3.]:
				if cam.is_position_in_frustum(start+Vector3(dx,dy,dz)): return false
	return true

func advance(dt: float, eye: Vector3, wet: bool):
	var dist:=eye.distance_to(global_position)
	mesh=near if dist<38. else far
	var ahead:=eye-global_position
	var blocked:=absf(ahead.x)<2.54 and ahead.z>=-2. and ahead.z<12. and absf(ahead.y)<3.
	if dist<64.:
		probe.transform=Transform3D(Basis.IDENTITY,global_position+Vector3(0,1.23,5.7))
		blocked=blocked or not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()
	if dwell>0.:
		dwell=maxf(dwell-dt,0.)
		if dwell==0.:
			if stop<2: stop+=1
			# Recycle only beyond the cull radius into an unseen entry.
			elif off_stage(eye):
				position.z=22.
				stop=0
			else: dwell=1.
	var gap:float=HALTS[stop]-position.z
	var desired:=0. if blocked or dwell>0. else minf(6.2,sqrt(maxf(gap,0.)*5.4))
	paint.set_shader_parameter("braking",float(desired<speed or desired==0.))
	paint.set_shader_parameter("rain",float(wet))
	speed=move_toward(speed,desired,dt*(4.3 if desired<speed else 1.8))
	var step:=0. if blocked else minf(speed*dt,gap)
	position.z+=step
	roll=fposmod(roll+step/.4277,TAU)
	paint.set_shader_parameter("roll",roll)
	if gap<=step and dwell==0.:
		speed=0.
		dwell=2.9 if stop==0 else 8.
