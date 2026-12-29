extends RefCounted
const Profile = preload("res://native/morozov_visual_profile.gd")
var night: GPUParticles3D
var drizzle: GPUParticles3D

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

func apply(climate, eye: Vector3):
	var scene = climate.scene
	var city = scene.districts
	var velocity: Vector2 = climate.wind_velocity
	var exposed := 0. if climate.canopy.blocked else 1.
	var drops: GPUParticles3D
	if drizzle and climate.state.region!=0 and drizzle.visible:
		drizzle.hide()
		drizzle.emitting = false
	if climate.state.region==0:
		var snow: GPUParticles3D = climate.weather.snowfall.particles
		snow.amount_ratio = exposed*climate.snowfall
		snow.visible = snow.amount_ratio>.001
		snow.process_material.gravity = Vector3(.095*velocity.x,-.44,.095*velocity.y)
		snow.process_material.direction = Vector3(velocity.x*.054,-1.,velocity.y*.054).normalized()
		if not drizzle:
			if climate.rainfall<.01: return
			drizzle = _shower(climate)
		drops = drizzle
	elif city.night_city:
		if not is_instance_valid(night) or night.get_parent()!=city.night_city:
			if climate.rainfall<.01: return
			night = _shower(city.night_city)
		drops = night
	else:
		drops = city.chapter.rain if city.aurelia else city.line.sky.rain
	if not drops: return
	if city.night_city or climate.state.region==0:
		drops.visible = exposed>0. and climate.rainfall>.01
		if drops.emitting!=drops.visible: drops.emitting = drops.visible
		drops.global_position = eye+Vector3.UP*7.
	else:
		# A preset disables its emitter immediately. Let the last shower
		# taper out with the live front and hide existing particles indoors.
		var wet: bool = city.chapter.raining if city.aurelia else city.line.sky.mode==3
		drops.visible = exposed>0. and (wet or climate.rainfall>.014)
		drops.emitting = wet or climate.rainfall>.014
	drops.amount_ratio = exposed*climate.rainfall
	drops.process_material.direction = Vector3(velocity.x*.44,-15.,velocity.y*.44).normalized()
