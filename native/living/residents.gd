extends Node3D
## Two residents circulate on opposite sidewalks near each relay. Never cross
## traffic or block a mission. The same slots follow district streaming.
const Walker = preload("res://native/aurelia_walker.gd")
var district := -1
var direction := [-1.,1.]
var pause := [0.,0.]
var metres := [0.,0.]
var speed := [0.,0.]
var next_probe := [0.,0.]

func _physics_process(dt: float):
	var city = get_parent()
	visible = is_instance_valid(city.scene) and not (city.aurelia or city.xinhai or city.night_city!=null)
	if not visible: return
	var eye: Vector3 = city.scene.player.position
	var zone: int = city.region(eye)
	if zone<0 or zone>=8: return
	var centre: Vector3 = city.point(zone)
	if district!=zone:
		district = zone
		position = centre
		for i in 2:
			if get_child_count()<=i:
				var person := Walker.new()
				person.setup(Color("374955") if i else Color("793b32"),i+zone,"Winter")
				add_child(person)
			else:
				get_child(i).identify(i+zone)
				get_child(i)._lod("mobile")
			get_child(i).position = Vector3(9.45 if i else -9.45,-.088,-33. if i else 27.)
	for i in 2:
		var person: Walker = get_child(i)
		var distance := person.global_position.distance_to(eye)
		person.visible = distance<75.
		if not person.visible: continue
		pause[i] = maxf(0.,pause[i]-dt)
		next_probe[i] -= dt
		if next_probe[i]<=0. and pause[i]<=0.:
			next_probe[i] = .16
			var from := person.global_position+Vector3.UP*.88
			var query := PhysicsRayQueryParameters3D.create(from,from+Vector3.BACK*direction[i]*.95,1)
			var street := get_world_3d().direct_space_state
			var end := absf(person.position.z)
			if (end>39. or end<13.) or not street.intersect_ray(query).is_empty():
				pause[i] = 1.1+i*.76
				direction[i] *= -1.
				speed[i] = 0.
				person.position.z = clampf(end,13.01,38.99)*signf(person.position.z)
			var foot := street.intersect_ray(PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*1.45,1))
			if foot and absf(foot.position.y)<.26: person.position.y = foot.position.y
		var target := PI if direction[i]>0 else 0.
		var stop: bool = pause[i]>0. or distance<1.34 or absf(angle_difference(person.rotation.y,target))>.12
		speed[i] = move_toward(speed[i],0. if stop else 1.09+.23*i,dt*3.8)
		person.rotation.y = rotate_toward(person.rotation.y,target,dt*4.)
		metres[i]+=dt*speed[i]
		person.position.z+=dt*speed[i]*direction[i]
		person.pose(metres[i],speed[i])
