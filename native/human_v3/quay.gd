extends RefCounted
## Time spent at the ferry board is pedestrian state. The crossing, boat and
## reservation remain under the port controller.
var pause := [0.,0.]
var last_post := [-1,-1]
var lane := [0.,0.]
var probe := PhysicsRayQueryParameters3D.new()
var check := [0.,0.]

func approach(port,i: int,x: float,z: float,dir: float,p: Vector3,dt: float) -> float:
	var actor = port.walkers[i]
	var mode: int = port.city.line.sky.mode
	var wet := mode==3
	actor.acting.late = mode==1
	actor.acting.exposure = float(wet)
	var side := signf(z)
	var ahead := (p.x-x)*dir
	var beside := absf(p.z-z)<.8 and p.y<2.5
	if check[i]<=0.:
		check[i]=.2
		var dodge := beside and ahead> -1. and ahead<3.4
		lane[i]=0.
		if dodge:
			probe.from=port.to_global(Vector3(x,.76,z))
			probe.to=port.to_global(Vector3(x+dir*.64,.76,z+side*1.02))
			probe.collision_mask=1
			if port.get_world_3d().direct_space_state.intersect_ray(probe).is_empty():
				lane[i]=side*.99
	else: check[i]-=dt
	var previous: float = actor.position.z
	if absf(previous-z)>1.2: previous=z
	var offset := move_toward(previous,z+lane[i],dt*.84)
	var pass_id := floori(port.strides[i]/32.)
	# Stop outside the boarding lane to face the sign, then turn back to
	# the route. No frame creates a new passenger or touches the ticket.
	if absf(x-4.4*dir)<.075 and last_post[i]!=pass_id:
		last_post[i]=pass_id
		pause[i]=(.85 if wet else 2.1)+.23*i
	pause[i]=maxf(0.,pause[i]-dt)
	actor.acting.activity.context = &"pier" if pause[i]>0. else &""
	return offset
