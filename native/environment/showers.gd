extends RefCounted
const Profile = preload("res://native/morozov_visual_profile.gd")
var exposure := 1.
var previous := Vector3.INF
var night: GPUParticles3D
var drizzle: GPUParticles3D
var current: GPUParticles3D
var suspended: GPUParticles3D
var speed:=1.
var exposed_rain:=false
var exposed_snow:=false

var front:=Vector2(-1.,0.)
var enabled:=true
var cabin:=false

func front_sample(rain:float,snow:float,open:bool,seated:bool):
	front=Vector2(rain,snow)
	enabled=open
	cabin=seated

func restore_motion():
	if is_instance_valid(suspended): suspended.speed_scale=speed
	suspended=null

# Execute after the district emitters. Do not restart or re-seed live rain.
func render(active:bool,hold:bool,above:float):
	if is_instance_valid(suspended) and (suspended!=current or not hold):
		restore_motion()
	if not is_instance_valid(current):return
	if hold and suspended!=current:
		suspended=current
		speed=current.speed_scale
		current.speed_scale=0.
	# Freeze the native long streaks, then yield them to the lens
	# pass. Do not leave solid suspended lines behind the world beads.
	current.visible=active and enabled and above<=.97 and exposed_rain and not hold

func _shower(parent) -> GPUParticles3D:
	var rain := GPUParticles3D.new()
	rain.name = "ColdRain"
	rain.amount = 318 if Profile.mobile() else 636
	rain.lifetime = 1.05
	rain.use_fixed_seed = true
	rain.seed = 419
	rain.visibility_aabb = AABB(Vector3(-19,-23,-19),Vector3(38,31,38))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(12,1,12)
	motion.spread = 4.
	motion.initial_velocity_min = 12.
	motion.initial_velocity_max = 17.
	motion.gravity = Vector3.DOWN*3.
	rain.process_material = motion
	var drop := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://native/environment/night_rain.gdshader")
	drop.material = mat
	rain.draw_pass_1 = drop
	parent.add_child(rain)
	return rain

func apply(climate, eye: Vector3, dt := 0.):
	var scene = climate.scene
	var city = scene.districts
	current=null
	exposed_rain=false
	exposed_snow=false
	var velocity: Vector2 = climate.wind_velocity
	# Cut emission immediately under a real roof. Ease back in on exit.
	if climate.canopy.blocked: exposure = 0.
	elif previous.distance_squared_to(eye)>100.: exposure = 1.
	else: exposure = move_toward(exposure,1.,dt*3.6)
	previous = eye
	var exposed := smoothstep(0.,1.,exposure) if enabled else 0.
	var rain:float=front.x if front.x>=0. else climate.rainfall
	var flakes:float=front.y if front.x>=0. else climate.snowfall
	var drops: GPUParticles3D
	if drizzle and climate.state.region!=0 and drizzle.visible:
		drizzle.hide()
		drizzle.emitting = false
	if climate.state.region==0:
		var snow: GPUParticles3D = climate.weather.snowfall.particles
		snow.amount_ratio = 0. if cabin else exposed*flakes
		exposed_snow=snow.amount_ratio>.001
		snow.visible = exposed_snow
		snow.process_material.gravity = Vector3(.095*velocity.x,-.44,.095*velocity.y)
		snow.process_material.direction = Vector3(velocity.x*.054,-1.,velocity.y*.054).normalized()
		if not drizzle:
			if rain<.01:return
			drizzle = _shower(climate)
		drops = drizzle
	elif city.night_city:
		if not is_instance_valid(night) or night.get_parent()!=city.night_city:
			if rain<.01: return
			night = _shower(city.night_city)
		drops = night
	else:
		drops = city.chapter.rain if city.aurelia else city.line.sky.rain
	if not drops: return
	current=drops
	if city.night_city or climate.state.region==0:
		drops.visible = exposed>0. and rain>.01
		if drops.emitting!=drops.visible: drops.emitting = drops.visible
		drops.global_position = eye+Vector3.UP*7.
	else:
		# A preset disables its emitter immediately. Let the last shower
		# taper out with the live front and hide existing particles indoors.
		var wet: bool = city.chapter.raining if city.aurelia else city.line.sky.mode==3
		drops.visible = exposed>0. and (wet or rain>.014)
		drops.emitting = wet or rain>.014
	exposed_rain=drops.visible
	drops.amount_ratio = exposed*rain
	drops.process_material.direction = Vector3(velocity.x*.44,-15.,velocity.y*.44).normalized()
