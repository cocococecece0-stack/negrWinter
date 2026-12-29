extends RefCounted
## Per-visit atmosphere. The authored rigs own the sun and lamp count.
## Shape their response to the front without accumulating colour feedback.
const Air = preload("res://native/environment/air_mass.gd")
const Maps = preload("res://native/morozov_surface_detail.gd")
const COAST := "res://assets/environment_sky/kloofendal.png"
const COLD := Color(.68,.81,1.)
const FILL := [.94,.89,.93,.92]
const CAST := [.15,.084,.064,.106]
const GLOSS := [.19,.32,.23,.17]
const ARC := [.0014,.00066,.00091,.00036]
var previous: Texture2D
var destination: Texture2D
var shown: Texture2D

func target(city, air: Air, sky: ProceduralSkyMaterial, to: Dictionary, arrived: bool):
	destination = sky.sky_cover
	if city.aurelia and city.chapter.daytime and not city.chapter.raining:
		destination = Maps.vram_plate(COAST)
		to.sky_cover_modulate = Color("c7dcf6bb")
		to.sun_angle_max = 2.4
		to.tonemap_exposure = .97
		to.ambient_light_color = Color("b6cce2")
		to.light_color = Color("ffe5bd")
	elif city.xinhai:
		to.tonemap_exposure = [1.015,1.045,.94,.976][air.mode]
		to.fog_depth_begin = maxf(26.,to.fog_depth_begin)
	elif air.region==Air.Region.NORTH:
		to.fog_depth_begin = [32.,30.,26.][air.mode]
		to.fog_depth_end = [672.,566.,218.][air.mode]
		to.fog_depth_curve = [1.44,1.32,1.18][air.mode]
	elif city.night_city:
		to.tonemap_exposure = 1.035
		to.fog_depth_begin = 28.
		to.fog_depth_end = 320.
		to.fog_density = .865
		to.shadow_bias = .024
		to.shadow_normal_bias = .44
	previous = destination if arrived else shown
	shown = previous
	if arrived: sky.sky_cover = destination

func project(sky: ProceduralSkyMaterial, u: float, tint: Color):
	# Change the cloud photograph only at zero contribution. The gradient,
	# directional sun and horizon continue through the midpoint.
	if previous!=destination:
		shown = previous if u<.5 else destination
		if sky.sky_cover!=shown: sky.sky_cover = shown
		tint.a *= smoothstep(.0,.49,absf(u-.5))
		sky.sky_cover_modulate = tint
		if u>=1.: previous = destination
	elif sky.sky_cover!=destination:
		sky.sky_cover = destination

func illuminate(air: Air, env: Environment, sun: DirectionalLight3D, current: Dictionary, flash: float):
	var zone := air.region
	var cloud := air.cloud
	var load := air.wetness
	sun.light_color = current.light_color.lerp(COLD,clampf(cloud*CAST[zone]+flash*.51,0.,.52))
	sun.light_energy = current.light_energy*(1.+flash)
	sun.light_specular = current.light_specular*(1.+load*GLOSS[zone])
	env.ambient_light_energy = current.ambient_light_energy*FILL[zone]*(1.+flash*.48)
	env.tonemap_exposure = current.tonemap_exposure*(1.+.023*air.mist-.032*flash)
	# Rotate the environment basis, not the sky material or radiance texture.
	# Weather integration stores elapsed seconds per city, not rendered frames.
	env.sky_rotation = Vector3(0.,sin(air.elapsed*ARC[zone]+air.sequence)*.38,0.)
	if env.fog_mode==Environment.FOG_MODE_DEPTH:
		var wet_air := air.mist*lerpf(.72,1.,air.humidity)
		var depth: float = current.fog_depth_end
		var limit: float = [137.,434.,288.,211.][zone]
		env.fog_depth_end = maxf(limit,depth*(1.-.27*wet_air))
