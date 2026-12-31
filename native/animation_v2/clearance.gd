extends RefCounted
## The optical camera never owns the gameplay ray. Distances are in metres.
var sphere:=SphereShape3D.new()
var probe:=PhysicsShapeQueryParameters3D.new()
var ray:=PhysicsRayQueryParameters3D.new()
var proxy:=Camera3D.new()
var pull:=0.
var arm:=INF
var radius:=.39
var hit:=""
var near_plane:=.07
var edges
var trees:Array[Vector3]=[]
var crowd:Array[Vector3]=[]
var original:Camera3D
var last_driver:=false
var last_output:=Vector3.INF
var blend:=0.
var from_pose:=Transform3D.IDENTITY

func _init():
	probe.shape=sphere
	probe.collision_mask=1
	ray.collision_mask=1
	ray.hit_from_inside=true
	proxy.name="Optics"

func reset():
	pull=0.
	arm=INF
	blend=0.
	last_output=Vector3.INF
	if proxy.is_inside_tree() and proxy.current and is_instance_valid(original) and original.is_inside_tree():
		original.make_current()

func scan(scene:Node,pivot:Vector3):
	crowd.clear()
	trees.clear()
	if edges and edges.available():
		for pos in edges.trees:
			if pos.distance_squared_to(pivot)<49.: trees.append(pos)
	for actor in scene.get_tree().get_nodes_in_group(&"motion_close"):
		if actor.is_visible_in_tree() and actor.global_position.distance_squared_to(pivot)<25.:
			crowd.append(actor.global_position)

# A vertical torso capsule represented by overlapping head and shoulder spheres.
func people(origin:Vector3,dir:Vector3,margin:float,limit:float) -> float:
	for at in crowd:
		for y in [.83,1.21,1.54]:
			var v:Vector3=at+Vector3.UP*y-origin
			var t:=dir.dot(v)
			var r:=margin+(.19 if y>1.4 else .26)
			var d2:=v.length_squared()-t*t
			if d2>=r*r or t<=0.: continue
			limit=minf(limit,maxf(0.,t-sqrt(r*r-d2)))
	for pos in trees:
		# Crown and trunk on the actual near/far shared plot.
		for layer:Vector2 in [Vector2(.6,.23),Vector2(1.22,.32),Vector2(1.94,.62),Vector2(2.75,.74),Vector2(3.62,.55)]:
			var v:Vector3=pos+Vector3.UP*layer.x-origin
			var t:=dir.dot(v)
			var r:=margin+layer.y
			var d2:=v.length_squared()-t*t
			if d2<r*r and t>0.: limit=minf(limit,maxf(0.,t-sqrt(r*r-d2)))
	return limit

func sweep(space:PhysicsDirectSpaceState3D,origin:Vector3,delta:Vector3,margin:float) -> float:
	var length:=delta.length()
	if length<.0001: return 0.
	var direction:=delta/length
	probe.transform=Transform3D(Basis.IDENTITY,origin)
	probe.motion=Vector3.ZERO
	radius=margin
	# Godot cast_motion ignores pre-existing overlaps. Find a valid envelope first.
	while true:
		sphere.radius=radius
		if space.intersect_shape(probe,1).is_empty(): break
		if radius<.044:
			radius=0.
			break
		radius*=.52
	var safe:=length
	if radius>0.:
		probe.motion=delta
		safe=maxf(0.,space.cast_motion(probe)[0]*length-.007)
	else:
		ray.from=origin
		ray.to=origin+delta
		var barrier:=space.intersect_ray(ray)
		if barrier: safe=maxf(0.,origin.distance_to(barrier.position)-.033)
	return people(origin,direction,radius,safe)

func first(space:PhysicsDirectSpaceState3D,eye:Transform3D,dt:float) -> Vector3:
	var forward:=-eye.basis.z
	var nearest:=people(eye.origin,forward,0.,.405)
	var inside:=false
	hit=""
	for offset in [Vector3.ZERO,eye.basis.x*.092,-eye.basis.x*.092,eye.basis.y*.066,-eye.basis.y*.066]:
		ray.from=eye.origin+offset
		ray.to=ray.from+forward*.41
		var obstacle:=space.intersect_ray(ray)
		if obstacle:
			nearest=minf(nearest,ray.from.distance_to(obstacle.position))
			hit=str(obstacle.collider.name)
			if offset==Vector3.ZERO and obstacle.normal.is_zero_approx(): inside=true
	var target:=maxf(0.,.402-nearest)
	pull=maxf(target,lerpf(pull,target,1.-exp(-10.*dt)))
	if pull>.0001: pull=minf(pull,sweep(space,eye.origin,-forward*(pull+.007),.12))
	if inside:
		# A moving door can engulf the start of the sweep. Recover to the
		# first free point behind the lens on the same optical axis.
		sphere.radius=.038
		probe.motion=Vector3.ZERO
		for j in range(1,13):
			probe.transform=Transform3D(Basis.IDENTITY,eye.origin-forward*.043*j)
			if space.intersect_shape(probe,1).is_empty():
				pull=.043*j
				break
	near_plane=clampf((nearest+pull)*.23,.018,.07)
	return eye.origin-forward*pull

func third(space:PhysicsDirectSpaceState3D,pivot:Vector3,desired:Vector3,dt:float) -> Vector3:
	var delta:=desired-pivot
	var safe:=sweep(space,pivot,delta,.392)
	if not is_finite(arm): arm=safe
	arm=minf(safe,lerpf(arm,safe,1.-exp(-7.*dt)))
	return pivot+delta.normalized()*arm

func display(source:Camera3D,at:Transform3D,near_z:float):
	original=source
	proxy.global_transform=at
	proxy.near=near_z
	proxy.far=source.far
	proxy.fov=source.fov
	proxy.cull_mask=source.cull_mask
	proxy.h_offset=source.h_offset
	proxy.v_offset=source.v_offset
	proxy.environment=source.environment
	if not proxy.current: proxy.make_current()

func expedition(p,space:PhysicsDirectSpaceState3D,dt:float):
	var eye:Camera3D=p.camera
	var shoulder=p.shoulder
	var current:=eye.get_viewport().get_camera_3d()
	if current!=eye and current!=proxy and current!=shoulder.view: return
	scan(p,eye.global_position)
	var at:=eye.global_transform
	at.origin=first(space,at,dt)
	if shoulder.enabled and shoulder.visible:
		var source:Camera3D=shoulder.view
		var out:=source.global_transform
		out.origin=third(space,at.origin,out.origin,dt)
		# Shoulder recomputes its requested pose from the eye each step.
		# Correct that output in place. Alternating view -> proxy -> view
		# every frame discards camera ownership and interpolation history.
		source.global_transform=out
		source.near=.048
		if not source.current: source.make_current()
	else:
		arm=INF
		if pull>.001 or near_plane<.069: display(eye,at,near_plane)
		elif proxy.current: eye.make_current()

func pacific(game,space:PhysicsDirectSpaceState3D,dt:float,sway:Vector2):
	var source:Camera3D=game.cam
	if not source.current and not proxy.current: return
	var car=game.car
	var inside:bool=car.occupied and car.cockpit and not car.swinging
	var at:=source.global_transform
	var pivot:Vector3=game.hero.global_position+Vector3.UP*1.35
	if car.occupied or car.swinging: pivot=car.to_global(car.spec.eye)
	if inside:
		at.origin+=at.basis*Vector3(0,sway.y,sway.x)
	elif not car.swinging:
		at.origin=third(space,pivot,at.origin,dt)
		if not car.occupied and pivot.distance_squared_to(car.position)<90.:
			var p:Vector3=car.to_local(pivot)
			var size:Vector3=car.spec.extent
			var hull:=AABB(Vector3(-size.x,.22,-size.z),Vector3(size.x*2.,size.y*.63,size.z*2.)).grow(.24)
			if not hull.has_point(p):
				var stop=hull.intersects_segment(p,car.to_local(at.origin))
				if stop!=null: at.origin=car.to_global(stop.lerp(p,.025))
	if inside!=last_driver and last_output.is_finite() and last_output.distance_to(at.origin)<10.:
		from_pose=proxy.global_transform
		blend=1.
	last_driver=inside
	if blend>0.:
		blend=maxf(0.,blend-dt*3.7)
		at=at.interpolate_with(from_pose,smoothstep(0.,1.,blend))
	last_output=at.origin
	display(source,at,.036 if inside or blend>0. else source.near)
	# MotionV2 hands rendering to the safety proxy during normal driving.
	# Preserve the borrowed camera and apply the calibrated lens only here.
	if inside and car.coach.cockpit_finish: proxy.fov=car.coach.cabin.fov_for(car.spec.key)

func airborne(p,space:PhysicsDirectSpaceState3D,dt:float)->int:
	var eye:Camera3D=p.camera
	var active:=eye.get_viewport().get_camera_3d()
	if active!=eye and active!=proxy and active!=p.shoulder.view: return 0
	var flight=p.flight
	var pivot:Vector3=p.global_position+Vector3.UP*.34
	scan(p,pivot)
	var angles:Basis=flight.camera_basis(dt,preload("../interface/options.gd").values.calm)
	var size:=eye.get_viewport().get_visible_rect().size
	var offset:Vector3=angles*flight.chase_offset(dt,size.aspect())
	var pos:=third(space,pivot,pivot+offset,dt)
	if pos.distance_squared_to(pivot)<1.15:
		# No safe boom under an awning. Hide the full rig and use the real eye.
		display(eye,Transform3D(angles,first(space,eye.global_transform,dt)),.035)
		return 1
	display(eye,Transform3D(angles,pos),.06)
	proxy.fov=flight.fov()
	return 0
