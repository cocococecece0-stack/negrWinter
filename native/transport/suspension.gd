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
		velocity += ((mean-heave)*218.-velocity*23.)*dt
		heave = clampf(heave+dt*velocity,mean-.047,mean+.047)
		bank = lerpf(bank,bank_target,1.-exp(-dt*11.))
		slope = lerpf(slope,pitch_target,1.-exp(-dt*11.))
	car.position.y = heave+car.Handling.RADIUS-car.Handling.HEIGHT
	patch.position.y = height(car.position)+.005-car.position.y
