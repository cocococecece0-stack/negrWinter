extends RefCounted
## Six existing jobs. The gate graph and mission own the stops.
var speed := PackedFloat32Array([0,0,0,0,0,0])
var blocked := PackedFloat32Array([0,0,0,0,0,0])
var probe := PhysicsRayQueryParameters3D.new()
var timer := 0.
var climate
var sampled := false

func move(street, dt: float, player: Vector3):
	if not sampled:
		sampled = true
		climate = street.city.scene.get_node_or_null("Climate")
	timer-=dt
	var inspect := timer<=0.
	if inspect: timer=.18
	for j: int in street.actors.size():
		var actor = street.actors[j]
		var gap: Vector3 = player-actor.position
		var distance := gap.length_squared()
		actor.visible = distance<75.*75.
		var job := j%2==0
		var halt: bool = (distance<3.61 or (j==street.speaker and street.remaining>0.))
		actor.speaking = halt
		# The outer two waypoints are the door and market. Only the inner
		# one has a work surface (at x=-1.56 and z=90 in each workshop).
		var inside: bool = actor.position.z>88.
		actor.busy = job and inside and not halt and street.pauses[j]>0.
		actor.acting.activity.context = &"book" if j==4 and actor.busy else &""
		actor.acting.late = true
		actor.acting.exposure = climate.rainfall if climate and actor.position.z<79. else 0.
		var stop: Vector3 = street._next_stop(j)
		if job and street.goals[j]==0: stop.z=89.93
		var delta: Vector3 = stop-actor.position
		var goal := delta.normalized()
		var face := gap if halt else delta
		var waiting: bool = street.pauses[j]>0.
		if waiting and not halt:
			street.pauses[j] = maxf(0.,street.pauses[j]-dt)
			if job: face=Vector3.RIGHT if inside else Vector3.LEFT
		var angle: float = atan2(-face.x,-face.z) if face.length_squared()>.001 else actor.rotation.y
		actor.rotation.y = rotate_toward(actor.rotation.y,angle,dt*3.7)
		var room := delta.length()
		if not halt and not waiting and room>.001:
			# Separate crossing foot traffic. A stationary worker keeps priority.
			for other in street.actors:
				if actor==other: continue
				var rel: Vector3 = other.position-actor.position
				if rel.length_squared()>4.: continue
				var advance := rel.dot(goal)
				if advance>.01 and absf(rel.cross(goal).y)<.68:
					room = minf(room,maxf(0.,advance-.81))
			if inspect:
				probe.collision_mask=1
				probe.from=actor.global_position+Vector3.UP*.84
				probe.to=probe.from+street.global_basis*goal*minf(1.,delta.length()+.26)
				blocked[j]=1. if not street.get_world_3d().direct_space_state.intersect_ray(probe).is_empty() else 0.
			if blocked[j]>0.: room = 0.
		var turning := absf(angle_difference(actor.rotation.y,angle))>.22
		var cruise := (1.19+.086*j if job else 1.49+.053*j)
		var target := 0. if halt or waiting or turning else minf(cruise,sqrt(6.*room))
		speed[j] = move_toward(speed[j],target,dt*3.45)
		var travel := 0. if halt or turning or waiting else minf(speed[j]*dt,room)
		if travel>0.:
			actor.position = actor.position.move_toward(stop,travel)
			street.steps[j] += travel
		if not waiting and not halt and actor.position.distance_squared_to(stop)<.000001:
			actor.position = stop
			speed[j] = 0.
			street._advance(j)
			if job and inside: street.pauses[j]=6.3+.17*j
		if actor.visible: actor.pose(street.steps[j],travel/maxf(dt,.0001))
