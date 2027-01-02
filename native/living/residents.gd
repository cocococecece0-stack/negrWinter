extends Node3D
## Two residents circulate on opposite sidewalks near each relay. Never cross
## traffic or block a mission. The same slots follow district streaming.
const Walker = preload("res://native/aurelia_walker.gd")
var patrons := preload("res://native/living/people_v4/patrons.gd").new()
var visits := [0,0]
var shelter := [0.,0.]
var district := -1
var resume := {}
var departed := {}
var away := false
var quiet_hours := false
var detour := [0.,0.]
var weather
var direction := [-1.,1.]
var pause := [0.,0.]
var metres := [0.,0.]
var speed := [0.,0.]
var next_probe := [0.,0.]
var pending := [0.,0.]
var destination := [INF,INF]
var homeward := [0.,0.]
# Both walkers share this query sequentially. Only physical street obstacles.
var probe := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.DOWN,1)

# Only change the direction of this existing lane. Keep the previous
# schedule so a cancelled walk or a local rewind releases the resident.
func request_end(i:int,z:float):
	if z==destination[i]: return
	if not is_finite(z):
		direction[i]=homeward[i]
	else:
		if not is_finite(destination[i]): homeward[i]=direction[i]
		var dz:float=z-get_child(i).global_position.z
		if absf(dz)>.32: direction[i]=signf(dz)
	destination[i]=z
	speed[i]=0.
	next_probe[i]=0.

func _physics_process(dt: float):
	var city = get_parent()
	visible = is_instance_valid(city.scene) and not (city.aurelia or city.xinhai or city.night_city!=null)
	if not visible:
		if not away and district>=0 and city.scene.player.life:
			departed[district] = city.scene.player.life.climate.clock.seconds
			away = true
		if is_instance_valid(city.scene) and (city.xinhai or city.night_city):
			patrons.update(city,city.scene.player.global_position,dt)
		else: patrons.clear()
		return
	if is_instance_valid(patrons.actor): patrons.clear()
	var eye: Vector3 = city.scene.player.position
	var zone: int = city.region(eye)
	if zone<0 or zone>=8:
		visible = false
		return
	var centre: Vector3 = city.point(zone)
	var stop: Vector3 = city.STOPS[zone]
	var local := int(stop.x>0.)
	if not weather: weather = city.scene.get_node("Weather")
	if district!=zone or away:
		var life = city.scene.player.life
		if district>=0:
			if life and not away: departed[district] = life.climate.clock.seconds
			for i in 2:
				var old: Walker = get_child(i)
				resume[2*district+i] = [old.position,old.rotation.y,metres[i],direction[i],pause[i],old.cycle,old.clock,old.acting.elapsed,visits[i],shelter[i]]
		district = zone
		away = false
		position = centre
		for i in 2:
			if get_child_count()<=i:
				var person := Walker.new()
				person.add_to_group("walking_resident")
				person.setup(Color("374955") if i else Color("793b32"),i+zone,"Winter")
				add_child(person)
			else:
				get_child(i).identify(i+zone)
				get_child(i)._lod("mobile",true)
			var walker: Walker = get_child(i)
			walker.life_pause = false
			walker.life_action = &""
			walker.feet.reset()
			# Put the waiting commuter on the actual shelter side in each district.
			var z := stop.z+1.28 if i==local else -33.
			walker.position = Vector3(9.45 if i else -9.45,-.088,z)
			shelter[i]=3.6+.18*zone if i==local else 0.
			visits[i]=0
			direction[i] = -1. if i==local else 1.
			pause[i] = 0.
			speed[i] = 0.
			next_probe[i] = 0.
			pending[i] = 0.
			destination[i] = INF
			detour[i] = 0.
			metres[i] = 0.
			walker.cycle = 0.
			walker.rotation.y = signf(stop.x)*PI*.5 if i==local else PI
			if resume.has(2*zone+i):
				var saved: Array = resume[2*zone+i]
				walker.position = saved[0]
				walker.rotation.y = saved[1]
				metres[i] = saved[2]
				direction[i] = saved[3]
				pause[i] = saved[4]
				walker.cycle = saved[5]
				walker.clock = saved[6]
				walker.acting.elapsed = saved[7]
				visits[i]=saved[8]
				shelter[i]=saved[9]
			# Re-enter a long-unloaded sidewalk at a verified ground contact.
			# Short trips keep the exact pose and gait phase.
			if life and departed.has(zone) and life.climate.clock.seconds-departed[zone]>18.:
				var schedule: Dictionary = life.citizens.describe("north/%d/%d"%[zone,i])
				if not schedule.is_empty() and not schedule.active:
					var start: Vector3 = schedule.position+Vector3.UP*.94
					var query := PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*1.35,1)
					var hit := get_world_3d().direct_space_state.intersect_ray(query)
					if hit and hit.normal.y>.9 and absf(hit.position.y)<.22 and start.distance_squared_to(eye)>6.25:
						walker.global_position = hit.position
						direction[i] = (1. if i==local else -1.)*(-1. if schedule.intent==&"return" else 1.)
						shelter[i] = 4. if schedule.intent==&"dwell" and i==local else 0.
						pause[i] = 1. if schedule.intent==&"rest" else 0.
			walker.stride = metres[i]
			walker.previous = INF
	for i in 2:
		var person: Walker = get_child(i)
		var distance := person.global_position.distance_to(eye)
		person.visible = distance<75.
		# Maintain the route and stop clocks outside the render radius. No
		# animation or physics queries there. No backlog on a chart switch.
		pending[i] += dt
		if not person.visible and pending[i]<.40: continue
		var step: float = pending[i]
		pending[i] = 0.
		_walk(i,person,step,eye,centre,stop,local,zone)

func _walk(i:int, person:Walker, dt:float, eye:Vector3, centre:Vector3, stop:Vector3, local:int, zone:int):
	var gap := eye-person.global_position
	# The solid end screen extends 2.70 m inwards at stop.z - 3. Pass
	# its open end on the sidewalk, inside the kerb at |x|=7.12.
	var wall_distance := absf(person.position.z-(stop.z-3.86)) if i==local else INF
	var clearance := minf(8.26,absf(stop.x)-3.24)
	var bypass := 1.-smoothstep(1.94,4.68,wall_distance)
	var lining_up := wall_distance<2.04 and absf(person.position.x)>clearance+.08
	shelter[i]=maxf(0.,shelter[i]-dt)
	person.acting.activity.context=&"shelter" if shelter[i]>0. else &""
	person.acting.exposure = 1. if weather.mode==2 else .0
	person.acting.late = quiet_hours or weather.mode==1
	pause[i] = maxf(0.,pause[i]-dt)
	next_probe[i] -= dt
	if next_probe[i]<=0. and pause[i]<=0. and shelter[i]<=0.:
		next_probe[i] = .16 if gap.length_squared()<900. else .36
		var from := person.global_position+Vector3.UP*.88
		var street := get_world_3d().direct_space_state
		var ahead: float = gap.z*direction[i]
		var end := absf(person.position.z)
		var outside := 1. if i else -1.
		var lane_error := eye.x-centre.x-outside*9.45
		var dodge := bypass<=.01 and absf(lane_error)<.88 and ahead> -1.15 and ahead<3.7 and absf(gap.y)<2.
		detour[i] = 0.
		var blocked := false
		if person.visible:
			probe.from = from
			if dodge:
				# Choose the clear half of this sidewalk. Always moving toward
				# the facade strands a walker behind an off-centre bystander.
				var offset := .88*(outside if absf(lane_error)<.06 else -signf(lane_error))
				probe.to = from+Vector3(offset+gap.x-lane_error,0.,direction[i]*.48)
				if street.intersect_ray(probe).is_empty():
					probe.to += Vector3.BACK*direction[i]*.57
					if street.intersect_ray(probe).is_empty(): detour[i] = offset
			probe.to = from+Vector3.BACK*direction[i]*.95
			blocked = not street.intersect_ray(probe).is_empty()
			probe.to = from-Vector3.UP*1.45
			var foot := street.intersect_ray(probe)
			if foot and absf(foot.position.y)<.26: person.position.y = foot.position.y
		if blocked and lining_up:
			speed[i] = 0.
		elif blocked and is_finite(destination[i]):
			pause[i] = .44
			speed[i] = 0.
		elif end>39. or end<13. or blocked:
			pause[i] = 1.1+i*.76
			direction[i] *= -1.
			speed[i] = 0.
			person.position.z = clampf(end,13.01,38.99)*signf(person.position.z)
	var target := PI if direction[i]>0 else 0.
	if shelter[i]>0.: target=signf(stop.x)*PI*.5
	var lateral: float = lerpf((9.45 if i else -9.45)+detour[i],clearance*(1. if i else -1.),bypass)
	var old_x := person.position.x
	if pause[i]<=0. and not person.life_pause and shelter[i]<=0.: person.position.x = move_toward(old_x,lateral,dt*.8)
	var yielding:bool = absf(gap.y)<2. and absf(gap.x)<.81 and gap.z*direction[i]>-.4 and absf(gap.z)<1.18
	var halt: bool = lining_up or person.life_pause or shelter[i]>0. or pause[i]>0. or yielding or absf(angle_difference(person.rotation.y,target))>.12
	var pace:=1.09+.23*i+.21*person.acting.exposure
	if quiet_hours: pace*=1.06 if i==local else .87
	speed[i] = move_toward(speed[i],0. if halt else pace,dt*3.8)
	person.rotation.y = rotate_toward(person.rotation.y,target,dt*4.)
	var next_z: float = person.position.z+dt*speed[i]*direction[i]
	if i==local and direction[i]>0. and person.position.z<stop.z+1.28 and next_z>=stop.z+1.28:
		visits[i]+=1
		shelter[i]=(5.3 if quiet_hours else 3.1)+fposmod(zone*.53+visits[i]*.72,2.4)
	var delta_m := Vector2(person.position.x-old_x,dt*speed[i]).length()
	metres[i]+=delta_m
	person.position.z = signf(person.position.z)*clampf(absf(next_z),12.99,39.01)
	if person.visible: person.pose(metres[i],delta_m/maxf(dt,.0001))
