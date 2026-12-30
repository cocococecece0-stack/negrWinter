extends RefCounted
## The GT chapter uses native render meshes, not a physics terrain. Cache
## the measured long slabs once. No per-frame raycasts or climate override.
var slabs: Array[AABB] = []
var floor_y := PackedFloat32Array([0.,0.,0.,0.])
var heave := 0.
var velocity := 0.
var bank := 0.
var slope := 0.
var patch: MeshInstance3D

func bind(car):
	if not car.city is Node3D: return
	for child in car.city.get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh: continue
		var box: AABB = child.transform*child.mesh.get_aabb()
		if box.size.z>=300. and absf(box.end.y)<.16: slabs.append(box)
	if slabs.is_empty(): return
	patch = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.83,5.48)
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://native/aurelia_art/contact.gdshader")
	plane.material = shadow
	patch.mesh = plane
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end = 48.
	car.add_child(patch)

func height(point: Vector3) -> float:
	var result := -.03
	for slab in slabs:
		var edge := minf(minf(point.x-slab.position.x,slab.end.x-point.x),
			minf(point.z-slab.position.z,slab.end.z-point.z))
		# Rounded tyre contact across a 22 cm shoulder.
		result = maxf(result,lerpf(-.03,slab.end.y,smoothstep(-.11,.11,edge)))
	return result

func update(car, dt: float):
	if slabs.is_empty(): return
	var yaw := Basis(Vector3.UP,car.heading)
	var mean := 0.
	for i in 4:
		var hub: Vector3 = car.wheels[i].position
		# Centre and both shoulders of the contact patch. A tyre starts
		# loading the spring before its hub crosses the kerb.
		var at: Vector3 = car.position+yaw*hub
		var shoulder := yaw.x*.096
		floor_y[i] = .70*height(at)+.15*(height(at+shoulder)+height(at-shoulder))
		mean += .25*floor_y[i]
	var pitch_target := clampf((floor_y[1]+floor_y[3]-floor_y[0]-floor_y[2])/(-2.*(car.spec.rear-car.spec.front)),-.022,.022)
	var bank_target := clampf((floor_y[2]+floor_y[3]-floor_y[0]-floor_y[1])/(4.*car.spec.track),-.035,.035)
	if dt<=0.:
		heave = mean
		velocity = 0.
		bank = bank_target
		slope = pitch_target
	else:
		var spring: float = car.spec.get("spring",1.)
		velocity += ((mean-heave)*218.*spring-velocity*23.*sqrt(spring))*dt
		heave = clampf(heave+dt*velocity,mean-.047,mean+.047)
		bank = lerpf(bank,bank_target,1.-exp(-dt*11.))
		slope = lerpf(slope,pitch_target,1.-exp(-dt*11.))
	car.position.y = heave+car.Handling.RADIUS-car.Handling.HEIGHT
	patch.position.y = height(car.position)+.005-car.position.y

# Rear tyre contacts only. One bounded batch per moving near vehicle,
# parented for teardown but left in world space after each contact.
class Wake extends MultiMeshInstance3D:
	const COUNT := 64
	var cursor := 0
	var time := 0.
	var last := -5.
	var fx := ShaderMaterial.new()

	func _init():
		top_level = true
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extra_cull_margin = 1.4
		fx.shader = preload("res://assets/transport/road/fittings/contact.gdshader")
		material_override = fx
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Ground footprint and six small droplets in a single surface.
		for j in 7:
			for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var q := uv-Vector2.ONE*.5
				var p := Vector3(q.x*.205,0,q.y*.425)
				if j>0:
					p = Vector3(q.x*.043,q.y*.069,j*.043)
					if j%2==1: p = Vector3(p.z*.2,p.y,p.z+p.x)
				st.set_normal(Vector3.UP)
				st.set_uv(uv)
				st.set_uv2(Vector2(j,0))
				st.add_vertex(p)
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = st.commit()
		multimesh.instance_count = COUNT
		clear_marks()

	func clear_marks():
		hide()
		set_process(false)
		multimesh.visible_instance_count = 0
		cursor = 0
		time = 0.
		last = -5.

	func stamp(at: Vector3, forward: Vector3, side: float, snow: float, strength: float):
		var frame := Basis.looking_at(forward,Vector3.UP)
		multimesh.set_instance_transform(cursor,Transform3D(frame,at+Vector3.UP*.008))
		multimesh.set_instance_custom_data(cursor,Color(time,snow,strength,side))
		cursor = (cursor+1)%COUNT
		last = time
		multimesh.visible_instance_count = mini(COUNT,multimesh.visible_instance_count+1)
		if not visible:
			fx.set_shader_parameter("clock",time)
			show()
			set_process(true)

	func _process(dt: float):
		time += dt
		fx.set_shader_parameter("clock",time)
		if time-last>3.: clear_marks()

var wake: Wake
var spacing := 0.

func marks(car, dt: float, road: int):
	if slabs.is_empty() or not car.occupied or road not in [car.Handling.Road.RAIN,car.Handling.Road.SNOW]: return
	var speed := absf(car.velocity)
	if speed<1.1: return
	spacing += speed*dt
	if spacing<.37: return
	if not wake:
		wake = Wake.new()
		car.add_child(wake)
	var frame := Basis(Vector3.UP,car.heading)
	var forward := -frame.z*signf(car.velocity)
	var load := clampf(speed*.05+absf(car.handling.slip)*2.+(.23 if car.handling.braking else 0.),.14,1.)
	# Fill skipped samples in reverse order at high speeds, bound long hitches.
	var total := mini(3,floori(spacing/.37))
	spacing = fmod(spacing,.37)
	for j in total:
		for i in [1,3]:
			var at: Vector3 = car.position+frame*car.wheels[i].position-forward*(spacing+(total-j-1)*.37)
			at.y = height(at)
			wake.stamp(at,forward,(-1. if i==1 else 1.)*signf(car.velocity),float(road==car.Handling.Road.SNOW),load)
