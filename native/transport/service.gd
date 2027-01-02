extends Node3D
## A city-local pool. Winter service runs on the two outer lanes of one
## existing east-west street per district. The yard uses its own clear aisle.
const Sound = preload("res://native/transport/audio.gd")
const Visual = preload("res://native/morozov_visual_profile.gd")
const Handling = preload("handling.gd")
const PERIOD := 212.
const ALIGN := 3.15
const LIMIT := 82.
var vans: Array[MeshInstance3D] = []
var voices: Array[Sound] = []
var hulls: Array[AnimatableBody3D] = []
var speed := [0.,0.]
var spin := [0.,0.]
var flags := [-1,-1]
var station := [-53.,68.]
var district := -1
var direction := 1.
var dwell := 0.
var timer := 0.
var near: Mesh
var far: Mesh
const Street=preload("garage/street.gd")
var bodies: Array[Street]=[]
var models: Array[String]=[]
var yard := false
const Winter = preload("winter.gd")
var coach: Winter
var wagon: Winter
var climate
var lane := 0.
var stop := 0.
var cursor := 0.
var bus_speed := 0.
var wait := 0.
var served := false
var crossing := false
var stamps := 0.
var approach := 0.

func _dispatch(city, zone: int):
	if not coach:
		climate = city.scene.get_node_or_null("Climate")
		coach = Winter.new()
		add_child(coach)
		coach.build(true)
		wagon = Winter.new()
		add_child(wagon)
		wagon.build(false)
		wagon.rotation.y = -PI*.5
	# North uses the coach on the second lane. The unused wagon would
	# otherwise load two more GLBs synchronously on first approach.
	if zone!=0: wagon.assign(zone)
	coach.assign(zone)
	wagon.sleep()
	coach.sleep()
	var shelter: Vector3 = city.STOPS[zone]
	lane = signf(shelter.x)*4.8
	approach = -signf(lane)
	stop = shelter.z-approach*1.38
	coach.rotation.y = -PI*.5 if zone==0 else (PI if approach<0. else 0.)
	cursor = stop-approach*18.
	bus_speed = 0.
	served = false
	crossing = false
	wait = 0.
	stamps = 0.

# The north mission block is obstructed. Its shuttle takes the verified
# westbound service lane at z=100 instead of crossing the structural set.
# Elsewhere the front leaf lines up with the existing relay shelter.
func _shuttle(dt: float, eye: Vector3, grip: float, wet: bool):
	if district==0: return
	if absf(cursor-eye.z)>PERIOD*.5:
		cursor += PERIOD*roundf((eye.z-cursor)/PERIOD)
		served = false
		bus_speed = 0.
		crossing = false
		wait = 0.
	var gap := INF
	if eye.y<3.3 and absf(eye.x-lane)<2.09 and (eye.z-cursor)*approach>=0.:
		gap = maxf(0.,(eye.z-cursor)*approach-4.67)
	var distance := (stop-cursor)*approach
	if not served and distance>=-.001:
		gap = minf(gap,maxf(distance,0.))
		if distance<.002:
			wait += dt
			if wait>=3.8: served = true
	# Acquire the crossing once the last horizontal vehicle has cleared.
	# Reserve both lanes as a unit so nobody has to stop across the other.
	if crossing and cursor*approach>9.: crossing = false
	if not crossing and cursor*approach>=-24. and cursor*approach<=9.:
		if absf(station[0]-lane)<6.1 or absf(station[1]-lane)<6.1:
			gap = minf(gap,maxf(0.,-cursor*approach-8.55))
		else: crossing = true
	var decel := 4.4*grip
	var aim := minf(7.2*sqrt(grip),sqrt(2.*decel*gap))
	var brake := aim<bus_speed or aim==0.
	bus_speed = move_toward(bus_speed,aim,dt*(decel if brake else 1.94*grip))
	var step := minf(bus_speed*dt,gap)
	if step>=gap: bus_speed = 0.
	cursor += step*approach
	coach.shader.set_shader_parameter("slide",smoothstep(0.,.45,wait)*(1.-smoothstep(3.32,3.8,wait)))
	coach.advance(Vector3(lane,-.085,cursor),eye,step,bus_speed,brake,dt,climate,wet)


func _load(profile: String) -> Mesh:
	if profile=="mobile":
		var packed:Mesh=preload("res://native/core/packs/district.gd").van()
		if packed:return packed
	var scene: Node = load("res://assets/transport/service_%s.glb"%profile).instantiate()
	var shell := scene as MeshInstance3D
	if not shell: shell = scene.find_children("*","MeshInstance3D",true,false)[0]
	var model := shell.mesh
	scene.free()
	return model

func build():
	if models.is_empty():
		near = _load("mobile" if Visual.mobile() else "pc")
		far = _load("mobile_far")
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(2.83,5.48)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://native/aurelia_art/contact.gdshader")
	shadow.material = contact
	var shader := ShaderMaterial.new()
	if models.is_empty():
		shader.shader = preload("res://native/transport/service.gdshader")
		shader.set_shader_parameter("panel",load("res://assets/transport/service.png"))
		shader.set_shader_parameter("grain",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
		shader.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
		shader.set_shader_parameter("snow",0. if yard else 1.)
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(2.22,2.47,4.88)
	var count:=1 if yard or coach else maxi(2,models.size())
	while speed.size()<count:
		speed.append(0.)
		spin.append(0.)
		flags.append(-1)
	for i in count:
		var van := MeshInstance3D.new()
		van.mesh = near
		van.name = "Delivery%d"%i
		var mat := shader.duplicate() as ShaderMaterial
		mat.set_shader_parameter("paint",Color("25847e") if yard else (Color("b86637") if i else Color("668898")))
		van.material_override = mat
		van.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		van.rotation.y = PI*.5 if yard or i else -PI*.5
		var patch := MeshInstance3D.new()
		patch.mesh = shadow
		patch.position.y = .033
		patch.visibility_range_end = 31.
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		van.add_child(patch)
		var hull := AnimatableBody3D.new()
		hull.sync_to_physics = false
		hull.collision_layer = 0
		hull.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = bounds
		shape.position.y = 1.28
		if not models.is_empty():
			var unit:=Street.new(models[i],Visual.mobile(),Color("317774"),4.87)
			bodies.append(unit)
			unit.mount(van,true)
			van.material_override=unit.finish
			shape.shape=BoxShape3D.new()
			shape.shape.size=unit.dimensions
			shape.position.y=unit.dimensions.y*.5
			patch.scale=Vector3(unit.dimensions.x/2.22,1.,unit.dimensions.z/4.88)
		hull.add_child(shape)
		van.add_child(hull)
		add_child(van)
		vans.append(van)
		voices.append(Sound.new())
		hulls.append(hull)

func _hide():
	if not visible: return
	visible = false
	if coach:
		coach.sleep()
		wagon.sleep()
	for i in vans.size():
		hulls[i].collision_layer = 0
		voices[i].silence()

func _present(i: int, p: Vector3, eye: Vector3, step: float, brake: bool, dt: float, wet := false, sight := LIMIT):
	var van := vans[i]
	var d := p.distance_squared_to(eye)
	spin[i] = fposmod(spin[i]+step/(.4277 if bodies.is_empty() else bodies[i].radius),TAU)
	if van.visible != (d<sight*sight): van.visible = d<sight*sight
	var collidable := d<20.*20.
	if collidable != (hulls[i].collision_layer!=0):
		hulls[i].collision_layer = int(collidable)
	if not van.visible:
		voices[i].silence()
		return
	van.position = p
	var close := d<36.*36.
	var want: Mesh=(near if close else far) if bodies.is_empty() else (bodies[i].near if close else bodies[i].far)
	if van.mesh!=want: van.mesh=want
	var mat := van.material_override as ShaderMaterial
	var mask := int(brake)+2*int(wet)+4*int(yard and step<0.)
	if flags[i]!=mask:
		flags[i] = mask
		mat.set_shader_parameter("braking",float(brake))
		mat.set_shader_parameter("rain",float(wet))
		mat.set_shader_parameter("reverse",float(yard and step<0.))
	if close:
		mat.set_shader_parameter("roll",spin[i])
		if yard and speed[i]==0.: voices[i].silence()
		else: voices[i].road(van,speed[i],brake,wet,dt)
	else:
		voices[i].silence()

# Agent in the swept lane, measured from the bumper. Limit this step even
# on a late incursion and keep the same margin when backing into the bay.
static func clearance(p: Vector3, eye: Vector3, sign_x: float) -> float:
	var ahead := (eye.x-p.x)*sign_x
	if ahead<0. or eye.y>3. or absf(eye.z-p.z)>1.97: return INF
	return maxf(0.,ahead-3.41)

func yard_step(dt: float, eye: Vector3, running: bool, wet := false):
	if eye.distance_squared_to(Vector3(32,0,0))>LIMIT*LIMIT:
		_hide()
		return
	if vans.is_empty():
		station[0] = 38.
		direction = -1.
		build()
	visible = true
	var x: float = station[0]
	var gap := absf((28. if direction<0. else 38.)-x)
	dwell = maxf(0.,dwell-dt)
	var clear := clearance(Vector3(x,0,0),eye,direction)
	var target := minf(2.6,sqrt(5.*minf(clear,gap))) if running and dwell==0. else 0.
	var braking: bool = target<speed[0] or target==0.
	speed[0] = move_toward(speed[0],target,dt*(2.65 if braking else 1.68))
	var step := minf(speed[0]*dt,minf(clear,gap))
	if step>=gap:
		dwell = 2.
		speed[0] = 0.
	elif step>=clear: speed[0] = 0.
	station[0] += direction*step
	_present(0,Vector3(station[0],-.086,0),eye,-direction*step,braking,dt,wet)
	if step>=gap: direction = -direction

func _physics_process(dt: float):
	if yard: return
	var city = get_parent()
	if not is_instance_valid(city.scene) or city.aurelia or city.xinhai or city.night_city!=null or not city.active:
		_hide()
		return
	if city.scene.transit.opened or city.bus.riding: return
	var player: Vector3 = city.scene.player.position
	var zone: int = city.region(player)
	if zone<0 or zone>=8:
		_hide()
		return
	var road: Vector3 = city.point(zone)
	# The mission block has no east-west carriageway through its centre.
	if zone==0: road.z += 100.
	var eye := player-road
	if (absf(eye.z)>LIMIT+4. and (zone==0 or absf(eye.x)>LIMIT+6. or absf(eye.z)>119.)) or absf(eye.x)>284.:
		_hide()
		return
	var entering := district!=zone or not visible or vans.is_empty()
	if city.bus.waiting and (city.bus.origin!=zone or not city.bus.nearby()): city.bus.waiting=false
	if district!=zone:
		district = zone
		position = road
		station = [eye.x-53.,eye.x+68.]
		speed = [0.,0.]
		_dispatch(city,zone)
	if vans.is_empty(): build()
	if vans.size()==1:
		vans.append(coach)
		hulls.append(coach.hull)
		voices.append(coach.sound)
	if entering:
		var second := coach if zone==0 else wagon
		vans[1] = second
		hulls[1] = second.hull
		voices[1] = second.sound
	visible = true
	timer += dt
	if not entering and absf(eye.z)>46. and (zone==0 or eye.distance_squared_to(Vector3(lane,0,cursor))>2116.) and timer<.10: return
	var delta := minf(timer,.15)
	timer = 0.
	var surface := Handling.surface_at(climate,position+Vector3(eye.x,0,0),false,Handling.Road.SNOW)
	var grip := .55 if surface==Handling.Road.ICE else (.88 if surface==Handling.Road.RAIN else .77)
	var wet := surface==Handling.Road.RAIN
	_shuttle(delta,eye,grip,wet)
	for i in 2:
		var s := 1. if i==0 else -1.
		var x: float = station[i]
		if absf(x-eye.x)>PERIOD*.5:
			x += PERIOD*roundf((eye.x-x)/PERIOD)
			speed[i] = 0.
			if zone==0 and i==1:
				wait=0.
				served=false
		var p := Vector3(x,-.085,ALIGN*s)
		var gap := clearance(p,eye,s)
		if i==1 and zone==0 and not served:
			var to_bay: float=x-city.bus.NORTH_X-city.bus.DOOR
			if to_bay>=-.001:
				gap=minf(gap,maxf(0.,to_bay))
				if to_bay<.002:
					wait+=delta
					if wait>=3.8: served=true
			coach.shader.set_shader_parameter("slide",smoothstep(0.,.45,wait)*(1.-smoothstep(3.32,3.8,wait)))
		if i==1 and zone==0 and eye.y<3.3 and absf(eye.z-p.z)<2.1 and (eye.x-x)*s>=0.:
			gap = minf(gap,maxf(0.,(eye.x-x)*s-4.67))
		if crossing and (lane-x)*s>=0.:
			gap = minf(gap,maxf(0.,(lane-x)*s-5.9))
		var junction := absf(x-roundf(x/100.)*100.)
		var target := minf((4.2+3.1*smoothstep(7.,25.,junction))*sqrt(grip),sqrt(9.*grip*gap))
		var brake: bool = target<speed[i] or target==0.
		speed[i] = move_toward(speed[i],target,delta*grip*(4.5 if brake else 2.1))
		var step := minf(gap,delta*speed[i])
		if step>=gap: speed[i] = 0.
		p.x += step*s
		station[i] = p.x
		if i==1:
			var active := vans[i] as Winter
			active.advance(p,eye,step,speed[i],brake,delta,climate,wet)
		else:
			_present(i,p,eye,step,brake,delta,wet)
			stamps += step
			if climate and step>0. and stamps>=.39 and p.distance_squared_to(eye)<64.:
				stamps = fmod(stamps,.39)
				for side in [-1.,1.]:
					climate.contact.wheel_contact(position+p+Vector3(-1.352,0,.86*side),Vector2.RIGHT,.68)
	city.bus.station_tick()
