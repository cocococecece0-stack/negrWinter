extends Node3D
## A city-local pool. Winter service runs on the two outer lanes of one
## existing east-west street per district. The yard uses its own clear aisle.
const Sound = preload("res://native/transport/audio.gd")
const Visual = preload("res://native/morozov_visual_profile.gd")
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
var yard := false

func _load(profile: String) -> Mesh:
	var scene: Node = load("res://assets/transport/service_%s.glb"%profile).instantiate()
	var shell := scene as MeshInstance3D
	if not shell: shell = scene.find_children("*","MeshInstance3D",true,false)[0]
	var model := shell.mesh
	scene.free()
	return model

func build():
	near = _load("mobile" if Visual.mobile() else "pc")
	far = _load("mobile_far")
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(2.83,5.48)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://native/aurelia_art/contact.gdshader")
	shadow.material = contact
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://native/transport/service.gdshader")
	shader.set_shader_parameter("panel",load("res://assets/transport/service.png"))
	shader.set_shader_parameter("grain",load("res://assets/blue_metal_plate_nor_gl_1k.jpg"))
	shader.set_shader_parameter("orm",load("res://assets/architecture/blue_metal_plate_arm_1k.jpg"))
	shader.set_shader_parameter("snow",0. if yard else 1.)
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(2.22,2.47,4.88)
	for i in (1 if yard else 2):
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
		hull.add_child(shape)
		van.add_child(hull)
		add_child(van)
		vans.append(van)
		voices.append(Sound.new())
		hulls.append(hull)

func _hide():
	if not visible: return
	visible = false
	for i in vans.size():
		hulls[i].collision_layer = 0
		voices[i].silence()

func _present(i: int, p: Vector3, eye: Vector3, step: float, brake: bool, dt: float, wet := false):
	var van := vans[i]
	var d := p.distance_squared_to(eye)
	spin[i] = fposmod(spin[i]+step/.4277,TAU)
	van.visible = d<LIMIT*LIMIT
	var collidable := d<20.*20.
	if collidable != (hulls[i].collision_layer!=0):
		hulls[i].collision_layer = int(collidable)
	if not van.visible:
		voices[i].silence()
		return
	van.position = p
	var close := d<36.*36.
	if close!=(van.mesh==near): van.mesh = near if close else far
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
	if city.scene.transit.opened: return
	var player: Vector3 = city.scene.player.position
	var zone: int = city.region(player)
	if zone<0 or zone>=8:
		_hide()
		return
	var road: Vector3 = city.point(zone)
	# The mission block has no east-west carriageway through its centre.
	if zone==0: road.z += 100.
	var eye := player-road
	if absf(eye.z)>LIMIT+4. or absf(eye.x)>284.:
		_hide()
		return
	var entering := district!=zone or not visible or vans.is_empty()
	if district!=zone:
		district = zone
		position = road
		station = [eye.x-53.,eye.x+68.]
		speed = [0.,0.]
	if vans.is_empty(): build()
	visible = true
	timer += dt
	if not entering and absf(eye.z)>46. and timer<.10: return
	var delta := minf(timer,.15)
	timer = 0.
	for i in 2:
		var s := 1. if i==0 else -1.
		var x: float = station[i]
		if absf(x-eye.x)>PERIOD*.5:
			x += PERIOD*roundf((eye.x-x)/PERIOD)
			speed[i] = 0.
		var p := Vector3(x,-.085,ALIGN*s)
		var gap := clearance(p,eye,s)
		var junction := absf(x-roundf(x/100.)*100.)
		var target := minf(4.2+3.1*smoothstep(7.,25.,junction),sqrt(7.*gap))
		var brake: bool = target<speed[i] or target==0.
		speed[i] = move_toward(speed[i],target,delta*(4. if brake else 1.9))
		var step := minf(gap,delta*speed[i])
		if step>=gap: speed[i] = 0.
		p.x += step*s
		station[i] = p.x
		_present(i,p,eye,step,brake,delta)
